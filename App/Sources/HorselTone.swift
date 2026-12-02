import SwiftUI
import AVFoundation
import HealthCore

/// "Egen tonkoll" (Hörsel 1.4): a rough check with the person's own headphones. For each ear and each of the six frequencies a pure sine tone
/// pulses and gets quieter step by step (`ToneCheck.levels`); "Jag hör den" notes the level heard, and the last level still heard is the result.
/// The result is saved as a test with source "egen" — never a diagnosis, never compared with a clinic test. No microphone, no permissions.

// MARK: - The sound

/// One sine tone in one ear. The render block runs on the audio thread and only reads a few plain numbers set from the main thread
/// (a stale read costs one buffer of the old value, which is harmless here).
private final class ToneVoice {
    var targetGain: Float = 0
    var channel = 0
    var frequency: Float = 1000
    private let engine = AVAudioEngine()
    private var node: AVAudioSourceNode?
    private var started = false

    func start() -> Bool {
        guard !started else { return true }
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { return false }
        #endif
        let rate = engine.outputNode.inputFormat(forBus: 0).sampleRate
        guard rate > 0, let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return false }
        var phase: Float = 0
        var gain: Float = 0
        let node = AVAudioSourceNode(format: format) { [unowned self] _, _, frames, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            let step = 2 * Float.pi * self.frequency / Float(rate)
            // About 15 ms to fade in or out, so a pulse never clicks.
            let slew: Float = 1 / Float(rate * 0.015)
            for i in 0..<Int(frames) {
                if gain < self.targetGain { gain = min(self.targetGain, gain + slew * max(self.targetGain, 0.001)) }
                else if gain > self.targetGain { gain = max(self.targetGain, gain - slew * max(gain, 0.001)) }
                let s = sinf(phase) * gain
                phase += step
                if phase > 2 * Float.pi { phase -= 2 * Float.pi }
                for (b, buf) in buffers.enumerated() {
                    let p = buf.mData?.assumingMemoryBound(to: Float.self)
                    p?[i] = (b == self.channel) ? s : 0
                }
            }
            return noErr
        }
        self.node = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { return false }
        started = true
        return true
    }

    func stop() {
        targetGain = 0
        guard started else { return }
        engine.stop()
        if let node { engine.detach(node) }
        node = nil
        started = false
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// The amplitude of a level on the app's own scale: 60 would be 0.5, every 20 less is ten times quieter.
    static func amplitude(level: Int) -> Float { Float(pow(10.0, -Double(60 - level) / 20.0) * 0.5) }
}

// MARK: - The run

@MainActor
private final class ToneRun: ObservableObject {
    enum Phase { case intro, between, running, result, failed }
    @Published var phase: Phase = .intro
    @Published var ear = 0            // 0 = left, 1 = right
    @Published var freq = 0           // index into HearingFrequencies.hz
    @Published var pulseOn = false
    /// quietest level heard per ear and frequency; nil = not heard.
    @Published var results: [[Int?]] = [Array(repeating: nil, count: 6), Array(repeating: nil, count: 6)]

    private let voice = ToneVoice()
    private var task: Task<Void, Never>?
    private var heardThisLevel = false
    private var ended = false

    static let levelSeconds = 3.0

    var stepNumber: Int { ear * 6 + freq + 1 }

    func begin() {
        guard voice.start() else { phase = .failed; return }
        ear = 0; freq = 0
        results = [Array(repeating: nil, count: 6), Array(repeating: nil, count: 6)]
        runFrequency()
    }

    /// After the pause "Vänster öra är klart".
    func continueWithRightEar() {
        guard voice.start() else { phase = .failed; return }
        ear = 1; freq = 0
        runFrequency()
    }

    func heard() { heardThisLevel = true }
    /// "Jag hör inget": this frequency is over with what was heard so far.
    func hearNothing() { ended = true }

    func stop() { task?.cancel(); task = nil; voice.stop(); pulseOn = false }

    private func runFrequency() {
        task?.cancel()
        phase = .running
        ended = false
        let myEar = ear, myFreq = freq
        task = Task { [weak self] in
            guard let self else { return }
            self.voice.channel = myEar
            self.voice.frequency = Float(HearingFrequencies.hz[myFreq])
            var lastHeard: Int? = nil
            levels: for level in ToneCheck.levels {
                self.heardThisLevel = false
                self.voice.targetGain = 0
                try? await Task.sleep(nanoseconds: 400_000_000)
                if Task.isCancelled { return }
                // Pulses (0.8 s tone, 0.4 s silence), so a hum in the head is not mistaken for the tone.
                for _ in 0..<max(Int(Self.levelSeconds / 1.2), 2) {
                    self.pulseOn = true
                    self.voice.targetGain = ToneVoice.amplitude(level: level)
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    self.voice.targetGain = 0
                    self.pulseOn = false
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    if Task.isCancelled { return }
                    if self.ended { break levels }
                    if self.heardThisLevel { break }
                }
                if self.heardThisLevel { lastHeard = level } else { break }
            }
            self.voice.targetGain = 0
            self.results[myEar][myFreq] = lastHeard
            self.advance()
        }
    }

    private func advance() {
        if freq < 5 { freq += 1; runFrequency() }
        else if ear == 0 { voice.stop(); phase = .between }
        else { voice.stop(); phase = .result }
    }

    var left: [Int] { ToneCheck.thresholds(quietestHeard: results[0]) }
    var right: [Int] { ToneCheck.thresholds(quietestHeard: results[1]) }
}

// MARK: - The sheet

struct ToneCheckSheet: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @StateObject private var run = ToneRun()
    private let m = Modules.module("horsel")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                    switch run.phase {
                    case .intro: intro
                    case .running: running
                    case .between: between
                    case .result: result
                    case .failed: failed
                    }
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Egen tonkoll")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { run.stop(); dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-tone-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara", action: save).saveKey().disabled(run.phase != .result).accessibilityIdentifier("horsel-tone-save")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .onDisappear { run.stop() }
        .accessibilityIdentifier("horsel-tone")
    }

    private func note(_ text: String) -> some View { Text(verbatim: text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Det här är en grov koll, inte ett test").font(.headline)
            note("Ta på dig hörlurar och sitt i ett tyst rum. Ställ in din volym en gång till något behagligt och rör den inte under kollen.")
            note("Du hör rena toner, först i vänster öra och sedan i höger, sex frekvenser i taget. Varje ton blir tystare steg för steg. Tryck ”Jag hör den” så länge du hör den. Hör du ingen ton, tryck ”Jag hör inget” eller vänta.")
            note(HearingRules.ownCheckNote)
            #if os(macOS)
            note("Kollen är tänkt för hörlurar på iPhone. Här används Macens ljud.")
            #endif
            Button { run.begin() } label: { Label("Börja med vänster öra", systemImage: "play.fill").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("horsel-tone-start")
        }
    }

    private var running: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: run.ear == 0 ? "Vänster öra" : "Höger öra").font(.headline)
            Text(verbatim: "\(HearingFrequencies.label[run.freq]) Hz · steg \(run.stepNumber) av 12").font(.subheadline).foregroundStyle(.secondary)
            ProgressView(value: Double(run.stepNumber - 1), total: 12).tint(m.ink(scheme))
            HStack(spacing: 8) {
                Image(systemName: run.pulseOn ? "speaker.wave.2.fill" : "speaker.fill").foregroundStyle(m.ink(scheme))
                Text(run.pulseOn ? "Ton spelas" : "Paus").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            ViewThatFits {
                HStack(spacing: 10) { heardButton; nothingButton }
                VStack(spacing: 10) { heardButton; nothingButton }
            }
        }
    }
    private var heardButton: some View {
        Button { run.heard() } label: { Label("Jag hör den", systemImage: "ear.fill").frame(maxWidth: .infinity, minHeight: 44) }
            .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("horsel-tone-heard")
    }
    private var nothingButton: some View {
        Button { run.hearNothing() } label: {
            Label("Jag hör inget", systemImage: "nosign").font(.headline).foregroundStyle(m.ink(scheme))
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(m.ink(scheme)))
        }
        .buttonStyle(.plain).accessibilityIdentifier("horsel-tone-nothing")
    }

    private var between: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vänster öra är klart").font(.headline)
            note("Nu kommer höger öra. Håll volymen som den är.")
            Button { run.continueWithRightEar() } label: { Label("Fortsätt med höger öra", systemImage: "play.fill").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("horsel-tone-right")
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Resultat av egen tonkoll").font(.headline)
            earBlock("Vänster öra", run.left)
            earBlock("Höger öra", run.right)
            note("Ett värde på \(ToneCheck.notHeard) dB betyder att tonen inte hördes ens vid den starkaste nivån i kollen.")
            Text(verbatim: HearingRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary)
            Button(action: save) { Label("Spara", systemImage: "checkmark").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("horsel-tone-save-main")
        }
        .accessibilityIdentifier("horsel-tone-result")
    }
    private func earBlock(_ name: String, _ v: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: name).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
            Text(verbatim: HearingRules.valueLine(v)).font(.subheadline)
        }
    }

    private var failed: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ljudet kunde inte startas").font(.headline)
            note("Kontrollera att ljudet inte används av en annan app och att hörlurarna är anslutna, och försök igen.")
            Button { run.phase = .intro } label: { Label("Tillbaka", systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m))
        }
    }

    private func save() {
        guard run.phase == .result else { return }
        store.put(ToneCheck.test(person: personID, day: Day.today, left: run.left, right: run.right), in: \.hearingTests)
        run.stop()
        dismiss()
    }
}
