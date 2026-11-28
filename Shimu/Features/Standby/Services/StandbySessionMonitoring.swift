@MainActor
protocol StandbySessionMonitoring {
    func start(onEvent: @escaping @MainActor (StandbySessionEvent) -> Void)
    func stop()
}
