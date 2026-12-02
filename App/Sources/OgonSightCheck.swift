import SwiftUI
import HealthCore

/// "Egen synkoll" (Ögon 1.5): a rough sight check on the screen. Per eye the person reads rows of five letters from large to small at arm's length;
/// the last row read is the result (decimal sight, `SightCheck.rows`). Saved as a test with source "egen" — never a diagnosis, never compared with a clinic test.
/// The letter size is rough: it assumes 40 cm and a typical screen (see `pointsPerMM`), which is why the sheet says "grov koll".

// MARK: - The run

@MainActor
private final class SightRun: ObservableObject {
    enum Phase { case intro, reading, between, result }
    @Published var phase: Phase = .intro
    @Published var eye = 0          // 0 = left, 1 = right
    @Published var row = 0          // index into SightCheck.rows
    @Published var letters = SightRun.draw()
    /// The smallest row read right per eye (nil = not even the first row).
    @Published var results: [Double?] = [nil, nil]

    static let alphabet = Array("CDEFHKNPRSZVO")
    static func draw() -> [Character] { (0..<5).map { _ in alphabet.randomElement()! } }

    func begin() { eye = 0; row = 0; results = [nil, nil]; letters = Self.draw(); phase = .reading }
    func continueWithRight() { eye = 1; row = 0; letters = Self.draw(); phase = .reading }

    /// "Jag ser dem": the row counts, the next smaller one follows; after the smallest the eye is done.
    func canRead() {
        results[eye] = SightCheck.rows[row]
        if row + 1 < SightCheck.rows.count { row += 1; letters = Self.draw() } else { finishEye() }
    }
    /// "Jag ser dem inte": the last row read is the result (nil if the first failed).
    func cannotRead() { finishEye() }

    private func finishEye() { phase = eye == 0 ? .between : .result }
}

// MARK: - The sheet

struct SightCheckSheet: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @StateObject private var run = SightRun()
    private let m = Modules.module("ogon")

    /// Points per millimetre of THIS screen. Mac: the screen's own size in millimetres (it follows the display mode, which changes the points per inch; the built-in 16-inch screen is 127 at the default mode, 96 at the larger-text mode). iPhone: no way to ask the glass, so by pixel density: 460 pixels per inch at 3x = 153 points per inch, 326 at 2x = 163 (an old iPhone SE).
    private var pointsPerMM: CGFloat {
        #if os(iOS)
        (UIScreen.main.nativeScale >= 3 ? 153.0 : 163.0) / 25.4
        #else
        if let s = NSScreen.main,
           let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
            let mm = CGDisplayScreenSize(id).width
            if mm > 100 { return s.frame.width / CGFloat(mm) }
        }
        return 127.0 / 25.4
        #endif
    }
    private let distanceCM = 40.0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                    switch run.phase {
                    case .intro: intro
                    case .reading: reading
                    case .between: between
                    case .result: result
                    }
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Egen synkoll")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-sight-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara", action: save).saveKey().disabled(run.phase != .result).accessibilityIdentifier("ogon-sight-save")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("ogon-sight")
    }

    private func note(_ text: String) -> some View { Text(verbatim: text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Det här är en grov koll, inte ett synprov").font(.headline)
            note("Håll skärmen på armlängds avstånd, ungefär 40 cm. Ha glasögon på om du använder dem. Sitt i bra ljus.")
            note("Täck ena ögat med handen. Du får rader med fem bokstäver, först stora och sedan mindre. Tryck ”Jag ser dem” när du kan läsa raden, annars ”Jag ser dem inte”. Först vänster öga, sedan höger.")
            note("Bokstävernas storlek är ungefärlig: den räknas för 40 cm och en vanlig skärm, så avståndet och skärmen påverkar siffran.")
            note(EyeRules.ownCheckNote)
            Button { run.begin() } label: { Label("Börja med vänster öga", systemImage: "play.fill").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("ogon-sight-start")
        }
    }

    private var reading: some View {
        let visus = SightCheck.rows[run.row]
        let mm = SightCheck.letterHeightMM(visus: visus, distanceCM: distanceCM)
        // A capital is about 0.72 of the font size, so the font is the letter height divided by that.
        let size = max(4, CGFloat(mm) * pointsPerMM / 0.72)
        return VStack(alignment: .leading, spacing: 14) {
            Text(run.eye == 0 ? "Vänster öga — täck höger" : "Höger öga — täck vänster").font(.headline)
            Text(verbatim: "Rad \(run.row + 1) av \(SightCheck.rows.count)").font(.subheadline).foregroundStyle(.secondary)
            ProgressView(value: Double(run.row), total: Double(SightCheck.rows.count)).tint(m.ink(scheme))
            Text(verbatim: run.letters.map(String.init).joined(separator: " "))
                .font(.system(size: size, weight: .regular, design: .default))
                .frame(maxWidth: .infinity, minHeight: 120).minimumScaleFactor(0.2).lineLimit(1)
                .accessibilityLabel("Bokstäver att läsa, rad \(run.row + 1) av \(SightCheck.rows.count)")
                .accessibilityIdentifier("ogon-sight-letters")
            ViewThatFits {
                HStack(spacing: 10) { canButton; cannotButton }
                VStack(spacing: 10) { canButton; cannotButton }
            }
        }
    }
    private var canButton: some View {
        Button { run.canRead() } label: { Label("Jag ser dem", systemImage: "eye.fill").frame(maxWidth: .infinity, minHeight: 44) }
            .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("ogon-sight-can")
    }
    private var cannotButton: some View {
        Button { run.cannotRead() } label: {
            Label("Jag ser dem inte", systemImage: "eye.slash").font(.headline).foregroundStyle(m.ink(scheme))
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(m.ink(scheme)))
        }
        .buttonStyle(.plain).accessibilityIdentifier("ogon-sight-cannot")
    }

    private var between: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vänster öga är klart").font(.headline)
            note("Nu kommer höger öga. Täck vänster öga med handen och håll samma avstånd.")
            Button { run.continueWithRight() } label: { Label("Fortsätt med höger öga", systemImage: "play.fill").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("ogon-sight-right")
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Resultat av egen synkoll").font(.headline)
            eyeBlock("Vänster öga", run.results[0])
            eyeBlock("Höger öga", run.results[1])
            Text(verbatim: EyeRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary)
            Button(action: save) { Label("Spara", systemImage: "checkmark").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("ogon-sight-save-main")
        }
        .accessibilityIdentifier("ogon-sight-result")
    }
    private func eyeBlock(_ name: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: name).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
            Text(verbatim: v.map { "Synskärpa \(Sv.text($0, decimals: 2))" } ?? "Ingen rad lästes").font(.subheadline)
        }
    }

    private func save() {
        guard run.phase == .result else { return }
        store.put(SightCheck.test(person: personID, day: Day.today, left: run.results[0], right: run.results[1]), in: \.eyeTests)
        dismiss()
    }
}
