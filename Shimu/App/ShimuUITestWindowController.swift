#if DEBUG
import AppKit
import SwiftUI

@MainActor
final class ShimuUITestWindowController {
    static let shared = ShimuUITestWindowController()

    private var window: NSWindow?

    private init() { }

    func show(appModel: ShimuAppModel, standby: StandbyController) {
        let hostingController = NSHostingController(
            rootView: MenuBarRootView()
                .environment(appModel)
                .environment(standby)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = "时幕 UI 测试"
        window.styleMask = [.titled, .closable, .resizable]
        window.setContentSize(NSSize(width: 420, height: 720))
        if let primaryScreen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint.zero) }) {
            let visibleFrame = primaryScreen.visibleFrame
            let origin = NSPoint(
                x: visibleFrame.midX - window.frame.width / 2,
                y: visibleFrame.midY - window.frame.height / 2
            )
            window.setFrameOrigin(origin)
        } else {
            window.center()
        }
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.isReleasedWhenClosed = false
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }
}
#endif
