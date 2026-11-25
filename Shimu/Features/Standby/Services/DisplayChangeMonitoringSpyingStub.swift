import CoreGraphics

#if DEBUG
@MainActor
final class DisplayChangeMonitoringSpyingStub: DisplayChangeMonitoring {
    /// Built-in display 1 and external display 3, lid open.
    var activeDisplayIDsToReturn: [CGDirectDisplayID] = [1, 3]
    private(set) var isMonitoring = false
    private var onChange: (@MainActor () -> Void)?

    func activeDisplayIDs() -> [CGDirectDisplayID] {
        activeDisplayIDsToReturn
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        isMonitoring = true
    }

    func stop() {
        onChange = nil
        isMonitoring = false
    }

    /// Simulates the lid opening or closing after `activeDisplayIDsToReturn` changed.
    func trigger() {
        onChange?()
    }
}
#endif
