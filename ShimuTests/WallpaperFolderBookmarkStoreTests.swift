import Foundation
import Testing
@testable import Shimu

@Suite("壁纸文件夹书签存储")
@MainActor
struct WallpaperFolderBookmarkStoreTests {
    @Test("保存并读取书签数据")
    func savesAndLoadsBookmarkData() throws {
        // Given
        let defaults = try makeDefaults(named: "save-load")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.save-load") }
        let store = WallpaperFolderBookmarkStore(defaults: defaults)
        let data = Data([1, 2, 3, 4])

        // When
        store.save(data)

        // Then
        #expect(store.load() == data)
    }

    @Test("删除书签数据")
    func removesBookmarkData() throws {
        // Given
        let defaults = try makeDefaults(named: "remove")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.remove") }
        let store = WallpaperFolderBookmarkStore(defaults: defaults)
        store.save(Data([9, 8, 7]))

        // When
        store.remove()

        // Then
        #expect(store.load() == nil)
    }

    private func makeDefaults(named name: String) throws -> UserDefaults {
        let suiteName = "com.alcolife.shimu.tests.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}

