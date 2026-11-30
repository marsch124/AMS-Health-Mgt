import XCTest

extension XCUIApplication {
    /// One step back in a navigation stack: the back button when it can be tapped, else the edge swipe (iOS 26's glass back
    /// button is not always the first button of the bar).
    func goBack() {
        let back = navigationBars.buttons.firstMatch
        if back.exists && back.isHittable { back.tap(); return }
        let from = coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let to = coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: to)
    }
}
