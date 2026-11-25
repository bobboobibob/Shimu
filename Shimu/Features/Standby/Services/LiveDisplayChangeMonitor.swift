import AppKit
import CoreGraphics

@MainActor
final class LiveDisplayChangeMonitor: DisplayChangeMonitoring {
    private var observer: (any NSObjectProtocol)?

    isolated deinit {
        stop()
    }

    func activeDisplayIDs() -> [CGDirectDisplayID] {
        DisplayList.active()
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                onChange()
            }
        }
    }

    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
    }
}
