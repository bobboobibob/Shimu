import CoreGraphics

#if DEBUG
@MainActor
final class ExternalBrightnessControllingSpyingStub: ExternalBrightnessControlling {
    /// Displays missing here do not answer over DDC.
    var brightnessByDisplayID: [CGDirectDisplayID: UInt16] = [3: 60]
    var setBrightnessResultToReturn = true
    var eventLog: StandbyEventLog?
    private(set) var readDisplayIDs: [CGDirectDisplayID] = []

    func brightness(of displayID: CGDirectDisplayID) async -> UInt16? {
        readDisplayIDs.append(displayID)
        return brightnessByDisplayID[displayID]
    }

    func setBrightness(_ value: UInt16, of displayID: CGDirectDisplayID) async -> Bool {
        eventLog?.record("ddc.set(\(displayID), \(value))")
        return setBrightnessResultToReturn
    }
}
#endif
