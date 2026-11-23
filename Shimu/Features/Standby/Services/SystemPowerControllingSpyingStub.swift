import Foundation

#if DEBUG
@MainActor
final class SystemPowerControllingSpyingStub: SystemPowerControlling {
    var sleepDisplaysResultToReturn = true
    var eventLog: StandbyEventLog?
    private(set) var holdAwakeCalls: [Bool] = []
    private(set) var releaseAwakeCallCount = 0
    private(set) var sleepDisplaysCallCount = 0

    var isHoldingAwake: Bool {
        holdAwakeCalls.count > releaseAwakeCallCount
    }

    func holdAwake(keepingDisplaysOn: Bool) {
        holdAwakeCalls.append(keepingDisplaysOn)
        eventLog?.record("power.hold(displaysOn: \(keepingDisplaysOn))")
    }

    func releaseAwake() {
        releaseAwakeCallCount += 1
        eventLog?.record("power.release")
    }

    func sleepDisplaysNow() async -> Bool {
        sleepDisplaysCallCount += 1
        eventLog?.record("power.sleepDisplays")
        return sleepDisplaysResultToReturn
    }
}
#endif
