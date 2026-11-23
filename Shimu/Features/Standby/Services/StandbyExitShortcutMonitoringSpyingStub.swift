import Foundation

#if DEBUG
@MainActor
final class StandbyExitShortcutMonitoringSpyingStub: StandbyExitShortcutMonitoring {
    var isAuthorized = true
    var startResultToReturn = true
    var eventLog: StandbyEventLog?
    private(set) var requestAuthorizationCallCount = 0
    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0
    private var onTrigger: (@MainActor () -> Void)?

    var isListening: Bool {
        onTrigger != nil
    }

    func requestAuthorization() {
        requestAuthorizationCallCount += 1
    }

    func start(onTrigger: @escaping @MainActor () -> Void) -> Bool {
        startCallCount += 1
        eventLog?.record("shortcut.start")
        guard startResultToReturn else { return false }
        self.onTrigger = onTrigger
        return true
    }

    func stop() {
        stopCallCount += 1
        eventLog?.record("shortcut.stop")
        onTrigger = nil
    }

    /// Simulates the person pressing the shortcut.
    func trigger() {
        onTrigger?()
    }
}
#endif
