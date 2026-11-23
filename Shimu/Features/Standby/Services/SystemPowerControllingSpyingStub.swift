import Foundation

#if DEBUG
@MainActor
final class SystemPowerControllingSpyingStub: SystemPowerControlling {
    var eventLog: StandbyEventLog?
    private(set) var holdAwakeCallCount = 0
    private(set) var releaseAwakeCallCount = 0

    var isHoldingAwake: Bool {
        holdAwakeCallCount > releaseAwakeCallCount
    }

    func holdAwake() {
        holdAwakeCallCount += 1
        eventLog?.record("power.hold")
    }

    func releaseAwake() {
        releaseAwakeCallCount += 1
        eventLog?.record("power.release")
    }
}
#endif
