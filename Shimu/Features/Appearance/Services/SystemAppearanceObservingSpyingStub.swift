#if DEBUG
@MainActor
final class SystemAppearanceObservingSpyingStub: SystemAppearanceObserving {
    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0
    private var onChange: (@MainActor (SystemAppearanceMode) -> Void)?

    func start(onChange: @escaping @MainActor (SystemAppearanceMode) -> Void) {
        startCallCount += 1
        self.onChange = onChange
    }

    func stop() {
        stopCallCount += 1
        onChange = nil
    }

    func simulateChange(to mode: SystemAppearanceMode) {
        onChange?(mode)
    }
}
#endif
