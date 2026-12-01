import SwiftUI
import HealthCore

/// "Lägg till mätning": weight, or blood pressure with Hemma / Mottagning, a day and a time. Becomes a `HealthMeasurement` through the store.
/// With an existing value it is the edit page (with "Ta bort", which can be undone).
struct EnheterMeasureForm: View {
    var card: Trend.Card?
    var editing: HealthMeasurement?
    var person: String?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    private let module = Modules.module("livslangd")
    private static let stockholm = TimeZone(identifier: "Europe/Stockholm") ?? .current

    @State private var kind: Trend.Card = .weight
    @State private var who = ""
    @State private var weightText = ""
    @State private var upperText = ""
    @State private var lowerText = ""
    @State private var setting = "Hemma"
    @State private var date = Date()
    @State private var loaded = false
    /// The other half of a blood pressure being edited (the lower value, when `editing` is the upper one).
    @State private var partner: HealthMeasurement?

    private var weight: Double? { Sv.number(weightText).value }
    private var upper: Double? { Sv.number(upperText).value }
    private var lower: Double? { Sv.number(lowerText).value }
    private var problem: String? {
        switch kind {
        case .weight:
            guard let w = weight else { return nil }
            return (20...400).contains(w) ? nil : "Vikten ska vara mellan 20 och 400 kg."
        default:
            guard let u = upper, let l = lower else { return nil }
            if !(50...300).contains(u) || !(30...200).contains(l) { return "Kontrollera värdena: övre mellan 50 och 300, undre mellan 30 och 200." }
            return u > l ? nil : "Det övre värdet måste vara större än det undre."
        }
    }
    private var valid: Bool {
        guard problem == nil else { return false }
        return kind == .weight ? weight != nil : (upper != nil && lower != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                if editing == nil {
                    Picker("Mått", selection: $kind) { Text("Vikt").tag(Trend.Card.weight); Text("Blodtryck").tag(Trend.Card.bloodPressure) }
                        .adaptiveSegmented().accessibilityIdentifier("measure-kind")
                    if store.data.livePeople.count > 1 {
                        Picker("Gäller", selection: $who) { ForEach(store.data.livePeople) { p in Text(p.name.components(separatedBy: " ").first ?? p.name).tag(p.id) } }
                            .accessibilityIdentifier("measure-person")
                    }
                }
                if kind == .weight {
                    LabeledContent("Vikt") {
                        HStack(spacing: 4) {
                            TextField("78,4", text: $weightText).multilineTextAlignment(.leading).accessibilityIdentifier("measure-weight").macTypingRow("78,4")
                                #if os(iOS)
                                .keyboardType(.decimalPad)
                                #endif
                            Text("kg").foregroundStyle(.secondary)
                        }
                    }
                } else {
                    LabeledContent("Övre") {
                        HStack(spacing: 4) {
                            TextField("124", text: $upperText).multilineTextAlignment(.leading).accessibilityIdentifier("measure-upper").macTypingRow("124")
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                            Text("mmHg").foregroundStyle(.secondary)
                        }
                    }
                    LabeledContent("Undre") {
                        HStack(spacing: 4) {
                            TextField("78", text: $lowerText).multilineTextAlignment(.leading).accessibilityIdentifier("measure-lower").macTypingRow("78")
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                            Text("mmHg").foregroundStyle(.secondary)
                        }
                    }
                    Picker("Var mättes det", selection: $setting) { Text("Hemma").tag("Hemma"); Text("Mottagning").tag("Mottagning") }
                        .adaptiveSegmented().accessibilityIdentifier("measure-setting")
                    Text("Hemma och mottagning ritas alltid som varsin linje.").font(.footnote).foregroundStyle(.secondary)
                }
                DatePicker("Dag", selection: $date, displayedComponents: .date).environment(\.timeZone, Self.stockholm).accessibilityIdentifier("measure-day")
                DatePicker("Klockslag", selection: $date, displayedComponents: .hourAndMinute).environment(\.timeZone, Self.stockholm).accessibilityIdentifier("measure-time")
                if let problem { Text(problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("measure-problem") }
                if editing != nil {
                    Section {
                        Button("Ta bort mätningen", role: .destructive) { remove() }.accessibilityIdentifier("measure-remove")
                    } footer: { Text("Du kan ångra direkt efteråt.") }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(editing == nil ? "Lägg till mätning" : "Ändra mätning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("measure-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara") { save() }.saveKey().disabled(!valid).accessibilityIdentifier("measure-save") }
            }
            .onAppear(perform: load)
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 420, minHeight: 420)
        #endif
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        who = person ?? store.personForNew
        if let card, card == .weight || card == .bloodPressure { kind = card }
        guard let e = editing else { return }
        who = e.meta.personID
        if let d = Day.date(e.day) {
            let parts = e.time.split(separator: ":").compactMap { Int($0) }
            var cal = Calendar(identifier: .gregorian); cal.timeZone = Self.stockholm
            date = cal.date(byAdding: .minute, value: parts.count >= 2 ? parts[0] * 60 + parts[1] : 12 * 60, to: d) ?? d
        }
        if e.kind == MeasureKind.weight.rawValue { kind = .weight; weightText = Sv.text(e.value, decimals: 1) }
        else {
            kind = .bloodPressure; setting = e.setting.isEmpty ? "Hemma" : e.setting
            let other = store.data.measurements.first { !$0.isRemoved && $0.id != e.id && $0.meta.personID == e.meta.personID && $0.day == e.day && $0.time == e.time && $0.setting == e.setting
                && $0.kind == (e.kind == MeasureKind.systolic.rawValue ? MeasureKind.diastolic.rawValue : MeasureKind.systolic.rawValue) }
            partner = other
            let up = e.kind == MeasureKind.systolic.rawValue ? e : other, low = e.kind == MeasureKind.diastolic.rawValue ? e : other
            upperText = up.map { Sv.text($0.value, decimals: 0) } ?? ""; lowerText = low.map { Sv.text($0.value, decimals: 0) } ?? ""
        }
    }

    private var dayText: String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = Self.stockholm; f.locale = Locale(identifier: "en_US_POSIX"); return f.string(from: date) }
    private var timeText: String { let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = Self.stockholm; f.locale = Locale(identifier: "en_US_POSIX"); return f.string(from: date) }

    private func save() {
        guard valid else { return }
        let day = dayText, time = timeText
        func make(_ id: String?, _ k: MeasureKind, _ v: Double, setting s: String, base: HealthMeasurement?) -> HealthMeasurement {
            var m = base ?? HealthMeasurement(id: id ?? newID("m"), meta: Meta(personID: who, provenance: .typed, origin: "Skrivet av mig"))
            m.kind = k.rawValue; m.value = v; m.unit = k.unit; m.day = day; m.time = time; m.setting = s
            return m
        }
        if kind == .weight, let w = weight {
            store.put(make(editing?.id, .weight, w, setting: "", base: editing), in: \.measurements)
        } else if let u = upper, let l = lower {
            let isUpper = editing?.kind != MeasureKind.diastolic.rawValue
            store.put(make(isUpper ? editing?.id : partner?.id, .systolic, u, setting: setting, base: isUpper ? editing : partner), in: \.measurements)
            store.put(make(isUpper ? partner?.id : editing?.id, .diastolic, l, setting: setting, base: isUpper ? partner : editing), in: \.measurements)
        }
        dismiss()
    }

    private func remove() {
        guard let e = editing else { return }
        let both = [e] + (partner.map { [$0] } ?? [])
        for m in both { store.remove(m.id, in: \.measurements) }
        store.showToast("Mätvärde borttaget") {
            for var m in both { m.meta.deletedAt = nil; store.put(m, in: \.measurements, action: "återställd") }
        }
        dismiss()
    }
}
