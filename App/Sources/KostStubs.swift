import SwiftUI
import HealthCore

// STUB — replaced by the "foto" lane (KostShared.swift). Delete this file when merging. Signatures are the fixed ones.

struct KostPhotoButton: View {
    let person: String
    let mealID: String
    var onSaved: (MealNote) -> Void = { _ in }
    var body: some View {
        Label("Foto", systemImage: "camera").font(.subheadline).accessibilityIdentifier("kost-photo-stub")
    }
}

struct PlateResultCard: View {
    let meal: MealNote
    var body: some View {
        Text(verbatim: meal.foods.joined(separator: ", ")).font(.footnote).accessibilityIdentifier("kost-plate-stub")
    }
}
