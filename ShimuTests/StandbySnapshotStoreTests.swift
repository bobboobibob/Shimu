import Foundation
import Testing
@testable import Shimu

@Suite("值守快照存储")
@MainActor
struct StandbySnapshotStoreTests {
    private let snapshot = StandbySnapshot(
        builtInDisplay: StandbySnapshot.BuiltInDisplayState(
            displayID: 1,
            brightness: 0.5,
            isAutoBrightnessEnabled: true
        ),
        disabledDisplayIDs: [3]
    )

    private func makeDefaults(named name: String) throws -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "com.alcolife.shimu.tests.standby.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return (defaults, suiteName)
    }

    @Test("保存后可以原样读回")
    func savesAndLoadsSnapshot() throws {
        // Given
        let context = try makeDefaults(named: "round-trip")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = StandbySnapshotStore(defaults: context.defaults)

        // When
        var recorded = snapshot
        recorded.disabledDisplayIdentities = [.init(displayID: 3, vendorNumber: 1, modelNumber: 2, serialNumber: 4)]
        store.save(recorded)

        // Then
        #expect(store.load() == recorded)
    }

    @Test("没有保存过时读到空")
    func loadsNilWhenMissing() throws {
        // Given
        let context = try makeDefaults(named: "missing")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = StandbySnapshotStore(defaults: context.defaults)

        // When
        let loaded = store.load()

        // Then
        #expect(loaded == nil)
    }

    @Test("清除后读到空")
    func clearsSnapshot() throws {
        // Given
        let context = try makeDefaults(named: "clear")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = StandbySnapshotStore(defaults: context.defaults)
        store.save(snapshot)

        // When
        store.clear()

        // Then
        #expect(store.load() == nil)
    }

    @Test("无法解析的快照会被丢弃")
    func dropsUnreadableSnapshot() throws {
        // Given
        let context = try makeDefaults(named: "unreadable")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        context.defaults.set(Data("not json".utf8), forKey: StandbySnapshotStore.key)
        let store = StandbySnapshotStore(defaults: context.defaults)

        // When
        let loaded = store.load()

        // Then
        #expect(loaded == nil)
        #expect(context.defaults.data(forKey: StandbySnapshotStore.key) == nil)
    }

    @Test("没有改动亮度和显示器时快照为空")
    func reportsEmptySnapshot() {
        // Given
        let emptySnapshot = StandbySnapshot(builtInDisplay: nil, disabledDisplayIDs: [])

        // When
        let isEmpty = emptySnapshot.isEmpty

        // Then
        #expect(isEmpty)
        #expect(!snapshot.isEmpty)
    }

    @Test("调暗过的外接显示器也能原样读回")
    func savesAndLoadsDimmedExternalDisplays() throws {
        // Given
        let context = try makeDefaults(named: "dimmed-external")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let store = StandbySnapshotStore(defaults: context.defaults)
        let dimmedSnapshot = StandbySnapshot(
            builtInDisplay: nil,
            disabledDisplayIDs: [],
            dimmedExternalDisplays: [StandbySnapshot.ExternalDisplayState(displayID: 3, brightness: 60)]
        )

        // When
        store.save(dimmedSnapshot)

        // Then
        #expect(store.load() == dimmedSnapshot)
        #expect(!dimmedSnapshot.isEmpty)
    }

    @Test("旧版本保存的快照仍能读出")
    func loadsSnapshotSavedBeforeDimAllMode() throws {
        // Given
        let context = try makeDefaults(named: "legacy")
        defer { context.defaults.removePersistentDomain(forName: context.suiteName) }
        let legacyJSON = #"{"builtInDisplay":{"displayID":1,"brightness":0.5,"isAutoBrightnessEnabled":true},"disabledDisplayIDs":[3]}"#
        context.defaults.set(Data(legacyJSON.utf8), forKey: StandbySnapshotStore.key)
        let store = StandbySnapshotStore(defaults: context.defaults)

        // When
        let loaded = store.load()

        // Then
        #expect(loaded == snapshot)
        #expect(loaded?.disabledDisplayIdentities == [])
    }
}
