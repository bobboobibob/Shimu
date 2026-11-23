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

    func enableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        enableCalls.append(displayIDs)
        eventLog?.record("displays.enable(\(displayIDs))")
        return stillDisabledIDsToReturn
    }
}
#endif
