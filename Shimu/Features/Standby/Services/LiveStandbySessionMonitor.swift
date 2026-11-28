import AppKit

@MainActor
final class LiveStandbySessionMonitor: StandbySessionMonitoring {
    static let screenLockedNotification = Notification.Name("com.apple.screenIsLocked")
    static let screenUnlockedNotification = Notification.Name("com.apple.screenIsUnlocked")

    private let workspace: NotificationCenter
    private let distributed: NotificationCenter
    private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    init(
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        distributedNotificationCenter: NotificationCenter = DistributedNotificationCenter.default()
    ) {
        workspace = workspaceNotificationCenter
        distributed = distributedNotificationCenter
    }

    isolated deinit { stop() }

    func start(onEvent: @escaping @MainActor (StandbySessionEvent) -> Void) {
        stop()
        let notifications: [(NotificationCenter, Notification.Name, StandbySessionEvent)] = [
            (workspace, NSWorkspace.willSleepNotification, .willSleep),
            (workspace, NSWorkspace.didWakeNotification, .didWake),
            (distributed, Self.screenLockedNotification, .screenDidLock),
            (distributed, Self.screenUnlockedNotification, .screenDidUnlock)
        ]
        for (center, name, event) in notifications {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { onEvent(event) }
            }
            observers.append((center, token))
        }
    }

    func stop() {
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
    }
}
