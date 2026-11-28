import AppKit

final class MenuBarWindowObservingView: NSView {
    weak var box: MenuBarWindowBox?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window { box?.window = window }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func isAccessibilityElement() -> Bool { false }
}
