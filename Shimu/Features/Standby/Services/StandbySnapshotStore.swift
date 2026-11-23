import Foundation

@MainActor
final class StandbySnapshotStore: StandbySnapshotStoring {
    static let key = "standbySnapshot.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> StandbySnapshot? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        guard let snapshot = try? JSONDecoder().decode(StandbySnapshot.self, from: data) else {
            // An unreadable snapshot can never be restored; dropping it stops the retry on every launch.
            defaults.removeObject(forKey: Self.key)
            return nil
        }
        return snapshot
    }

    func save(_ snapshot: StandbySnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
    }

    func clear() {
        defaults.removeObject(forKey: Self.key)
    }
}
