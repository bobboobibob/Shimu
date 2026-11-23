import CoreGraphics

@MainActor
protocol ExternalDisplayControlling {
    func activeExternalDisplayIDs() -> [CGDirectDisplayID]
    /// Returns the displays that were disabled.
    func disableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID]
    /// Returns the displays that are still disabled.
    func enableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID]
}
