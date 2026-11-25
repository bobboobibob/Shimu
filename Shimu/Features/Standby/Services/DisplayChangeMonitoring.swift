import CoreGraphics

@MainActor
protocol DisplayChangeMonitoring {
    func activeDisplayIDs() -> [CGDirectDisplayID]
    /// Calls `onChange` whenever a display turns on or off, such as when the lid opens or closes.
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}
