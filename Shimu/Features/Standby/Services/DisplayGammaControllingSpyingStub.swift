import CoreGraphics

#if DEBUG
@MainActor
final class DisplayGammaControllingSpyingStub: DisplayGammaControlling {
    var dimResultToReturn = true
    var eventLog: StandbyEventLog?
    private(set) var dimmedDisplayIDs: Set<CGDirectDisplayID> = []
    private(set) var dimCallCount = 0

    func dim(_ displayID: CGDirectDisplayID, by factor: Float) -> Bool {
        dimCallCount += 1
        eventLog?.record("gamma.dim(\(displayID))")
        if dimResultToReturn {
            dimmedDisplayIDs.insert(displayID)
        }
        return dimResultToReturn
    }

    func restore(_ displayID: CGDirectDisplayID) {
        eventLog?.record("gamma.restore(\(displayID))")
        dimmedDisplayIDs.remove(displayID)
    }

    func announceColorsRestored() {
        eventLog?.record("gamma.announce")
    }
}
#endif
