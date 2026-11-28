#if DEBUG
@MainActor
final class StandbySessionMonitoringSpyingStub: StandbySessionMonitoring {
    private var onEvent: (@MainActor (StandbySessionEvent) -> Void)?
    var isMonitoring: Bool { onEvent != nil }

    func start(onEvent: @escaping @MainActor (StandbySessionEvent) -> Void) {
        self.onEvent = onEvent
    }

    func stop() { onEvent = nil }

    func trigger(_ event: StandbySessionEvent) { onEvent?(event) }
}
#endif
