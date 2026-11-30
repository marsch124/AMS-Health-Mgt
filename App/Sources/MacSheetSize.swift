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
