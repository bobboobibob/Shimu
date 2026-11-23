import Foundation

@MainActor
protocol SystemPowerControlling {
    /// Keeps the system, and optionally the displays, from idling to sleep until `releaseAwake()`.
    func holdAwake(keepingDisplaysOn: Bool)
    func releaseAwake()
    /// Puts every display to sleep now. Returns false when the request failed.
    func sleepDisplaysNow() async -> Bool
}
