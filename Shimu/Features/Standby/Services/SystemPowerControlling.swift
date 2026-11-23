import Foundation

@MainActor
protocol SystemPowerControlling {
    /// Keeps the system and the displays from idling to sleep until `releaseAwake()`. The displays must
    /// stay awake: a sleeping display locks the screen, and AI agents can no longer see or click it.
    func holdAwake()
    func releaseAwake()
}
