import Foundation
import Testing
@testable import Shimu

@Suite("系统壁纸记录扩散到所有空间")
struct WallpaperStoreFanOutTests {
    private let newURL = URL(fileURLWithPath: WallpaperStoreFixture.newPath)

    @Test("把新壁纸写入所有显示器与空间的记录")
    func copiesNewestEntryEverywhere() throws {
        // Given
        let store = WallpaperStoreFixture.afterPublicAPIWrite()

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        guard case .updated(let data, let updatedEntries) = outcome else {
            Issue.record("Expected an update, got \(outcome)")
            return
        }
        #expect(updatedEntries == 3)
        let paths = WallpaperStoreFixture.desktopPaths(in: data)
        #expect(paths.count == 8)
        #expect(paths.values.allSatisfy { $0 == WallpaperStoreFixture.newPath })
    }

    @Test("保留待机等其他记录")
    func preservesOtherEntries() throws {
        // Given
        let store = WallpaperStoreFixture.afterPublicAPIWrite()

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        guard case .updated(let data, _) = outcome,
              let root = try PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary else {
            Issue.record("Expected an update, got \(outcome)")
            return
        }
        let allSpaces = root["AllSpacesAndDisplays"] as? NSDictionary
        #expect(allSpaces?["Type"] as? String == "idle")
        #expect(allSpaces?["Desktop"] == nil)
        let display = (root["Displays"] as? NSDictionary)?["D1"] as? NSDictionary
        #expect(display?["Idle"] != nil)
        #expect(display?["Type"] as? String == "individual")
    }

    @Test("所有空间已是同一张时不改动")
    func reportsAlreadyApplied() {
        // Given
        let new = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.newPath)
        let laterUse = WallpaperStoreFixture.desktopEntry(
            WallpaperStoreFixture.newPath,
            lastSet: Date(timeIntervalSinceReferenceDate: 900)
        )
        let store = WallpaperStoreFixture.store(
            displays: ["D1": new],
            spaces: ["S1": (defaultDesktop: laterUse, displays: ["D1": new])]
        )

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        #expect(outcome == .alreadyApplied)
    }

    @Test("系统尚未记录新壁纸时不改动")
    func waitsForRecordedWallpaper() {
        // Given
        let old = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.oldPath)
        let store = WallpaperStoreFixture.store(
            displays: ["D1": old],
            spaces: ["S1": (defaultDesktop: old, displays: ["D1": old])]
        )

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        #expect(outcome == .wallpaperNotRecorded)
    }

    @Test("同一张图有多条记录时以最近一次设置为准")
    func prefersMostRecentlySetEntry() throws {
        // Given
        let stale = WallpaperStoreFixture.desktopEntry(
            WallpaperStoreFixture.newPath,
            lastSet: Date(timeIntervalSinceReferenceDate: 100),
            placement: "fit"
        )
        let latest = WallpaperStoreFixture.desktopEntry(
            WallpaperStoreFixture.newPath,
            lastSet: Date(timeIntervalSinceReferenceDate: 300),
            placement: "fill"
        )
        let store = WallpaperStoreFixture.store(
            displays: ["D1": stale],
            spaces: ["S1": (defaultDesktop: latest, displays: ["D1": stale])]
        )

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        guard case .updated(let data, let updatedEntries) = outcome,
              let root = try PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary else {
            Issue.record("Expected an update, got \(outcome)")
            return
        }
        #expect(updatedEntries == 2)
        let display = ((root["Displays"] as? NSDictionary)?["D1"] as? NSDictionary)?["Desktop"] as? NSDictionary
        let content = display?["Content"] as? NSDictionary
        #expect(content?["EncodedOptionValues"] as? Data == Data("fill".utf8))
    }

    @Test("不创建原本没有的壁纸记录")
    func doesNotCreateMissingSlots() {
        // Given
        let old = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.oldPath)
        let new = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.newPath)
        let store = WallpaperStoreFixture.store(
            displays: ["D1": new],
            spaces: ["S1": (defaultDesktop: nil, displays: ["D1": old])]
        )

        // When
        let outcome = WallpaperStoreFanOut.fanOut(storeData: store, imageURL: newURL)

        // Then
        guard case .updated(let data, let updatedEntries) = outcome else {
            Issue.record("Expected an update, got \(outcome)")
            return
        }
        #expect(updatedEntries == 1)
        #expect(WallpaperStoreFixture.desktopPaths(in: data).keys.sorted() == ["display/D1", "space/S1/D1"])
    }

    @Test("结构无法识别时放弃修改")
    func rejectsUnknownLayout() throws {
        // Given
        let missingSpaces = try PropertyListSerialization.data(
            fromPropertyList: ["Displays": [String: Any]()],
            format: .binary,
            options: 0
        )

        // When
        let missingSpacesOutcome = WallpaperStoreFanOut.fanOut(storeData: missingSpaces, imageURL: newURL)
        let garbageOutcome = WallpaperStoreFanOut.fanOut(storeData: Data("garbage".utf8), imageURL: newURL)

        // Then
        #expect(missingSpacesOutcome == .unrecognizedFormat)
        #expect(garbageOutcome == .unrecognizedFormat)
    }
}
