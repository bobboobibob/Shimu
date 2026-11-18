import AppKit

@MainActor
final class LiveSystemAppearanceObserver: SystemAppearanceObserving {
    private let application: NSApplication
    private var observation: NSKeyValueObservation?
    private var continuation: AsyncStream<SystemAppearanceMode>.Continuation?
    private var consumptionTask: Task<Void, Never>?

    #if DEBUG
    private(set) var observationRegistrationCount = 0
    #endif

    init(application: NSApplication = .shared) {
        self.application = application
    }

    func start(onChange: @escaping @MainActor (SystemAppearanceMode) -> Void) {
        guard consumptionTask == nil else { return }

        let (stream, continuation) = AsyncStream.makeStream(
            of: SystemAppearanceMode.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        self.continuation = continuation
        observation = application.observe(\.effectiveAppearance, options: [.new]) { _, change in
            guard let appearance = change.newValue else { return }
            let mode: SystemAppearanceMode = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? .dark
                : .light
            continuation.yield(mode)
        }
        #if DEBUG
        observationRegistrationCount += 1
        #endif
        consumptionTask = Task { @MainActor in
            for await mode in stream {
                guard !Task.isCancelled else { return }
                onChange(mode)
            }
        }
    }

    func stop() {
        consumptionTask?.cancel()
        continuation?.finish()
        observation?.invalidate()
        consumptionTask = nil
        continuation = nil
        observation = nil
    }

    isolated deinit {
        stop()
    }
}
