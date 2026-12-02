import SwiftUI
import HealthCore

/// The first start: who are the two of you? Birth day and sex are asked because vaccine schedules and the
/// published risk formulas need them — nothing else.
struct FirstStartView: View {
    @EnvironmentObject private var store: Store
    @State private var people: [Draft] = [Draft(), Draft()]
    struct Draft { var name = ""; var born = ""; var sex = "" }
    private let module = Modules.module("livslangd")

    private var ready: Bool { people.contains { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty } && people.allSatisfy { $0.born.isEmpty || Day.isExact($0.born) } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Välkommen. Appen håller era hälsouppgifter på ett ställe: era egna dokument, vacciner och värden — i er iCloud, låst med Face ID eller Touch ID.")
                        .font(.subheadline).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(people.indices, id: \.self) { i in
                    Section(i == 0 ? "Person 1 (du som använder den här enheten)" : "Person 2 (kan fyllas i senare)") {
                        TextField("Namn", text: $people[i].name).multilineTextAlignment(.leading).accessibilityIdentifier("first-name-\(i)").macTypingRow("Namn")
                        TextField("Född, ÅÅÅÅ-MM-DD", text: $people[i].born).multilineTextAlignment(.leading).accessibilityIdentifier("first-born-\(i)").macTypingRow("Född, ÅÅÅÅ-MM-DD")
                        #if os(iOS)
                            .keyboardType(.numbersAndPunctuation)
                        #endif
                        if !people[i].born.isEmpty && !Day.isExact(people[i].born) { Text("Skriv dagen som 1968-04-12.").font(.footnote).foregroundStyle(.secondary) }
                        Picker("Kön i formlerna", selection: $people[i].sex) {
                            Text("Välj").tag(""); Text("Man").tag("man"); Text("Kvinna").tag("kvinna")
                        }
                    }
                }
                Section { Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary) }
            }
            .formStyle(.grouped)
            // The main button stays in view at the bottom: below the fold of a phone it was not seen at all.
            .safeAreaInset(edge: .bottom) {
                Button("Börja") { save() }.buttonStyle(MainButtonStyle(module: module)).disabled(!ready)
                    .padding(.horizontal, Look.side).padding(.vertical, 8).background(.bar)
                    .accessibilityIdentifier("first-start-save")
            }
            .pictureScroll()
            .navigationTitle("AMS Health Mgt")
        }
    }

    private func save() {
        var made: [Person] = []
        for (i, d) in people.enumerated() where !d.name.trimmingCharacters(in: .whitespaces).isEmpty {
            made.append(Person(meta: Meta(personID: ""), name: d.name.trimmingCharacters(in: .whitespaces), born: d.born, sex: d.sex, order: i))
        }
        guard let first = made.first else { return }
        store.device.operatorID = first.id
        store.device.activePersonID = first.id
        store.putAll(made, in: \.people, action: "ny")
    }
}
