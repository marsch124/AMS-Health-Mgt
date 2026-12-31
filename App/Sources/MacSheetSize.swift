import SwiftUI

extension View {
    /// A sheet's minimum size on the Mac only. On iPhone a fixed minimum width wider than the screen pushes the title
    /// and the Avbryt/Spara buttons off the edges (seen on the 402 pt wide iPhone), so there it asks for nothing.
    @ViewBuilder func macSheetFrame(minWidth: CGFloat, minHeight: CGFloat) -> some View {
        #if os(macOS)
        self.frame(minWidth: minWidth, minHeight: minHeight)
        #else
        self
        #endif
    }
}

/// The owner's words (0.7.1): "we can't write from right to left." In a grouped form on the Mac, typed text sits against
/// the right edge. On the Mac every typed field therefore stands in a visible box after its label, and the typing starts
/// at the box's left edge. Since 1.6.3 the iPhone has the same box: an empty row with only a name did not show where to type.
struct TypingRow<Field: View>: View {
    let label: String
    @ViewBuilder let field: () -> Field
    init(_ label: String, @ViewBuilder field: @escaping () -> Field) { self.label = label; self.field = field }
    var body: some View {
        #if os(macOS)
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if !label.isEmpty { Text(label) }
            field().macBoxed()
        }
        #else
        LabeledContent(label) { field().macBoxed() }
        #endif
    }
}

extension View {
    /// The box around a typed field (see `TypingRow`), on every device since 1.6.3.
    @ViewBuilder func macBoxed() -> some View {
        #if os(macOS)
        self.labelsHidden().textFieldStyle(.seen).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        #else
        self.textFieldStyle(.seen)
        #endif
    }
    /// A bare `TextField("Rubrik", …)` row: on the Mac the label in front and the box after it; on the iPhone the box with its own words in it.
    @ViewBuilder func macTypingRow(_ label: String) -> some View {
        #if os(macOS)
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if !label.isEmpty { Text(label) }
            self.macBoxed()
        }
        #else
        self.macBoxed()
        #endif
    }
}
