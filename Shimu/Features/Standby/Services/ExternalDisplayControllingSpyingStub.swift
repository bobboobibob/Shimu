import CoreGraphics

#if DEBUG
@MainActor
final class ExternalDisplayControllingSpyingStub: ExternalDisplayControlling {
    var activeExternalDisplayIDsToReturn: [CGDirectDisplayID] = [3]
    /// nil disables every requested display.
    var disabledIDsToReturn: [CGDirectDisplayID]?
    /// Displays that stay disabled after `enableDisplays`.
    var stillDisabledIDsToReturn: [CGDirectDisplayID] = []
    var disableHandler: (@MainActor ([CGDirectDisplayID]) async -> [CGDirectDisplayID])?
    var identitiesByDisplayID: [CGDirectDisplayID: ExternalDisplayIdentity] = [:]
    var enableHandler: (@MainActor ([CGDirectDisplayID], [ExternalDisplayIdentity]) async -> [CGDirectDisplayID])?
    private(set) var enableIdentityCalls: [[ExternalDisplayIdentity]] = []
    var eventLog: StandbyEventLog?
    private(set) var disableCalls: [[CGDirectDisplayID]] = []
    private(set) var enableCalls: [[CGDirectDisplayID]] = []

    func activeExternalDisplayIDs() -> [CGDirectDisplayID] {
        activeExternalDisplayIDsToReturn
    }

    func disableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        disableCalls.append(displayIDs)
        eventLog?.record("displays.disable(\(displayIDs))")
        if let disableHandler {
            return await disableHandler(displayIDs)
        }
        return disabledIDsToReturn ?? displayIDs
    }

    func displayIdentities(for displayIDs: [CGDirectDisplayID]) -> [ExternalDisplayIdentity] {
        displayIDs.map { id in
            identitiesByDisplayID[id] ?? ExternalDisplayIdentity(
                displayID: id, vendorNumber: 0x10AC, modelNumber: 0x2701, serialNumber: id
            )
        }
    }

    func enableDisplays(_ displayIDs: [CGDirectDisplayID], matching identities: [ExternalDisplayIdentity]) async -> [CGDirectDisplayID] {
        enableIdentityCalls.append(identities)
        enableCalls.append(displayIDs)
        eventLog?.record("displays.enable(\(displayIDs))")
        if let enableHandler { return await enableHandler(displayIDs, identities) }
        return stillDisabledIDsToReturn
    }
}
#endif
