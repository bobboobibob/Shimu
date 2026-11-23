import Foundation

@MainActor
protocol StandbySnapshotStoring {
    func load() -> StandbySnapshot?
    func save(_ snapshot: StandbySnapshot)
    func clear()
}
