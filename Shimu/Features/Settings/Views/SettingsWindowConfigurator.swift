import SwiftUI

struct SettingsWindowConfigurator: NSViewRepresentable {
    let title: String

    final class WindowObservingView: NSView {
        var settingsTitle = ""

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configureWindow()
        }

        func configureWindow() {
            guard let window else { return }
            if !window.styleMask.contains(.fullSizeContentView) {
                window.styleMask.insert(.fullSizeContentView)
            }
            window.title = settingsTitle
            window.titleVisibility = .visible
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .none
            window.isOpaque = false
            window.backgroundColor = .clear
            window.standardWindowButton(.zoomButton)?.isEnabled = false
            window.standardWindowButton(.miniaturizeButton)?.isEnabled = false
        }
    }

    func makeNSView(context: Context) -> WindowObservingView {
        let view = WindowObservingView()
        view.settingsTitle = title
        return view
    }

    func updateNSView(_ view: WindowObservingView, context: Context) {
        view.settingsTitle = title
        view.configureWindow()
    }
}
