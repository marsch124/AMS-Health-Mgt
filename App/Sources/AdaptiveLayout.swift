import SwiftUI

/// A row that sits side by side at normal text sizes and stacks at the accessibility sizes, so a mark's word and the text
/// beside it never break in the middle of a word ("Planer / ad av mig") at the largest text size.
struct AdaptiveRow<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2, content: content)
        } else {
            HStack(spacing: spacing, content: content)
        }
    }
}

/// A segmented switch at normal sizes; at the accessibility sizes a menu, because a segmented control does not grow with the text.
struct AdaptiveSegmented: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize { content.pickerStyle(.menu).fixedSize(horizontal: false, vertical: true) } else { content.pickerStyle(.segmented) }
    }
}

extension View {
    func adaptiveSegmented() -> some View { modifier(AdaptiveSegmented()) }
}
