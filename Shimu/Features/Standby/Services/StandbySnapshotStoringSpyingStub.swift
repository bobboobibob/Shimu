import Foundation

#if DEBUG
@MainActor
final class StandbySnapshotStoringSpyingStub: StandbySnapshotStoring {
    var storedSnapshot: StandbySnapshot?
    var eventLog: StandbyEventLog?
    private(set) var savedSnapshots: [StandbySnapshot] = []
    private(set) var clearCallCount = 0

    func load() -> StandbySnapshot? {
        storedSnapshot
    }

    func save(_ snapshot: StandbySnapshot) {
        savedSnapshots.append(snapshot)
        storedSnapshot = snapshot
        eventLog?.record("snapshot.save")
    }

    func clear() {
        clearCallCount += 1
        storedSnapshot = nil
        eventLog?.record("snapshot.clear")
    }
}
#endif
