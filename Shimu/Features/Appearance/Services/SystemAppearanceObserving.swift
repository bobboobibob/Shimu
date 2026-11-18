@MainActor
protocol SystemAppearanceObserving: AnyObject {
    func start(onChange: @escaping @MainActor (SystemAppearanceMode) -> Void)
    func stop()
}
