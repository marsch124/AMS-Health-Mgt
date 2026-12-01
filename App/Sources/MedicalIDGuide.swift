import SwiftUI
import HealthCore
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// "Medicinskt ID på iPhone": the app cannot write into Apple's Medical ID, so it shows the steps and, per Apple field,
/// the text to put there with a "Kopiera" button. "Klart, jag har fört över" stamps the day and the card's print, so the
/// card can say later whether it has changed since. The steps and field names come from the facts file (source + date);
/// with an empty file the steps are simply not shown.
struct MedicalIDGuide: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Ticks only while the sheet is open — a help for the person, never stored.
    @State private var typed: Set<String> = []
    @State private var copied: String?
    private let m = Modules.module("allergier")
    private let facts = AllergiFacts.shared

    var body: some View {
        let card = AllergiRules.card(store.data, person: personID)
        let fields = card.isBlank ? [] : AllergiRules.medicalIDFields(card)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Medicinskt ID på iPhone").font(.title2.weight(.bold)).accessibilityIdentifier("medicalid-screen")
                    Text(verbatim: card.name).font(.subheadline).foregroundStyle(.secondary)
                    Text("Appen kan inte skriva i Apples Medicinskt ID. Gör så här på din iPhone:").font(.body)
                    #if os(macOS)
                    Text("Medicinskt ID finns bara på iPhone. Öppna den här sidan där, eller kopiera härifrån.").font(.footnote).foregroundStyle(.secondary)
                    #endif
                    steps
                    if card.isBlank {
                        Text("Nödkortet är inte ifyllt än.").font(.body).foregroundStyle(.secondary).accessibilityIdentifier("medicalid-empty")
                    } else {
                        ForEach(fields) { field($0) }
                    }
                    locked
                    Label(AllergiRules.medicalIDLine(AllergiRules.medicalIDState(store.data, person: personID)), systemImage: "heart.text.square")
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("medicalid-state")
                    source
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Look.side)
            }
            foot(blank: card.isBlank)
        }
        .background(.background)
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 600)
        .accessibilityIdentifier("medicalid")
    }

    @ViewBuilder private var steps: some View {
        if !facts.medicalIDSteps.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(facts.medicalIDSteps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\(i + 1).").font(.body.weight(.semibold)).foregroundStyle(m.ink(scheme)).monospacedDigit()
                        Text(verbatim: step).font(.body).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityIdentifier("medicalid-steps")
        }
    }

    private func field(_ f: MedicalIDField) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: f.appleName).font(.headline)
            Text(verbatim: f.text).font(.body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                if f.copyable {
                    SmallButton(word: copied == f.key ? "Kopierat" : "Kopiera", module: m, symbol: copied == f.key ? "checkmark" : "doc.on.doc") { copy(f) }
                        .accessibilityIdentifier("medicalid-copy-\(f.key)")
                } else {
                    Text("Väljs i Hälsa-appen, går inte att klistra in.").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Button { if typed.contains(f.key) { typed.remove(f.key) } else { typed.insert(f.key) } } label: {
                    Label("Inskrivet", systemImage: typed.contains(f.key) ? "checkmark.circle.fill" : "circle")
                        .font(.footnote.weight(.semibold)).foregroundStyle(typed.contains(f.key) ? m.ink(scheme) : .secondary)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(typed.contains(f.key) ? "Ja" : "Nej")
                .accessibilityIdentifier("medicalid-typed-\(f.key)")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vaccinCardLook()
        .accessibilityIdentifier("medicalid-field-\(f.key)")
    }

    @ViewBuilder private var locked: some View {
        if !facts.medicalIDLocked.isEmpty {
            PartHeading(text: "Så ser andra det", module: m)
            ForEach(Array(facts.medicalIDLocked.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Every fact with its source and the day it was checked.
    @ViewBuilder private var source: some View {
        if let url = URL(string: facts.medicalIDSource), !facts.medicalIDSource.isEmpty {
            HStack(spacing: 4) {
                Link("Källa: Apple", destination: url).font(.footnote)
                if !facts.checked.isEmpty { Text(verbatim: "· kontrollerad \(facts.checked)").font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }

    private func foot(blank: Bool) -> some View {
        Group {
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { footButtons(blank: blank) } }
            else { HStack(spacing: 8) { footButtons(blank: blank) } }
        }
        .padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 14)
        .background(.background)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder private func footButtons(blank: Bool) -> some View {
        Button { dismiss() } label: { Label("Avbryt", systemImage: "xmark") }
            .buttonStyle(NodkortButtonStyle(module: m, main: false))
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("medicalid-cancel")
        Button { done() } label: { Label("Klart, jag har fört över", systemImage: "checkmark") }
            .buttonStyle(NodkortButtonStyle(module: m, main: true))
            .keyboardShortcut(.return, modifiers: .command)     // ⌘Return; Enter never saves
            .disabled(blank)
            .accessibilityIdentifier("medicalid-done")
    }

    private func done() {
        guard let p = store.data.person(personID) else { dismiss(); return }
        store.put(AllergiRules.markedInLine(p, data: store.data), in: \.people)
        dismiss()
    }

    /// The copied text is marked private (kept out of clipboard-history tools) and is gone after two minutes. On the iPhone it
    /// stays on that device; from the Mac it may reach the person's own iPhone through Apple's shared clipboard — which is the point there.
    private func copy(_ f: MedicalIDField) {
        #if os(iOS)
        UIPasteboard.general.setItems([[UTType.plainText.identifier: f.text]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
        #else
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(f.text, forType: .string)
        pb.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        pb.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        // The Mac has no expiry of its own: after two minutes the text is taken away again, unless something else was copied since.
        let stamp = pb.changeCount
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000_000)
            if NSPasteboard.general.changeCount == stamp { NSPasteboard.general.clearContents() }
        }
        #endif
        copied = f.key
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if copied == f.key { copied = nil }
        }
    }
}
