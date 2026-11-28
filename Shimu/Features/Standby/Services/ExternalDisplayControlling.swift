import CoreGraphics

@MainActor
protocol ExternalDisplayControlling {
    func activeExternalDisplayIDs() -> [CGDirectDisplayID]
    func displayIdentities(for displayIDs: [CGDirectDisplayID]) -> [ExternalDisplayIdentity]
    /// Returns the displays that were disabled.
    func disableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID]
    /// Returns the displays that are still disabled.
    func enableDisplays(_ displayIDs: [CGDirectDisplayID], matching identities: [ExternalDisplayIdentity]) async -> [CGDirectDisplayID]
}

extension ExternalDisplayControlling {
    func enableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        await enableDisplays(displayIDs, matching: [])
    }
}
