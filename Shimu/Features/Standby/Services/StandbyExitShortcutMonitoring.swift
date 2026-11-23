import Foundation

/// Listens for the keyboard shortcut that ends standby while the screen is too dark to use the mouse.
@MainActor
protocol StandbyExitShortcutMonitoring {
    /// Whether macOS allows Shimu to listen for key presses (Input Monitoring).
    var isAuthorized: Bool { get }
    /// Shows the system prompt the first time and adds Shimu to the Input Monitoring list.
    func requestAuthorization()
    /// Starts listening and calls `onTrigger` when the shortcut is pressed. Returns false when listening
    /// could not start, for example because Input Monitoring is not allowed.
    func start(onTrigger: @escaping @MainActor () -> Void) -> Bool
    func stop()
}
