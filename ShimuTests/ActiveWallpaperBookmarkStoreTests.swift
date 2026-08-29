import Foundation
import Testing
@testable import Shimu

@Suite("当前壁纸书签存储")
@MainActor
struct ActiveWallpaperBookmarkStoreTests {
    @Test("保存并读取书签数据")
    func savesAndLoadsBookmarkData() throws {
        // Given
        let suiteName = makeSuiteName(suffix: "save-load")
        let defaults = try makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ActiveWallpaperBookmarkStore(defaults: defaults)
        let bookmark = Data([1, 2, 3])

        // When
        store.save(bookmark)

        // Then
        #expect(store.load() == bookmark)
    }

    @Test("删除书签后不再返回数据")
    func removesBookmarkData() throws {
        // Given
        let suiteName = makeSuiteName(suffix: "remove")
        let defaults = try makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ActiveWallpaperBookmarkStore(defaults: defaults)
        store.save(Data([9, 8, 7]))

        // When
        store.remove()

        // Then
        #expect(store.load() == nil)
    }

    @Test("真实文件书签可以创建并解析")
    func createsAndResolvesBookmarkForReadableFile() throws {
        // Given
        let suiteName = makeSuiteName(suffix: "resolve")
        let defaults = try makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ActiveWallpaperBookmarkStore(defaults: defaults)
        let fileURL = FileManager.default.temporaryDirectory
            .appending(path: "Shimu-active-bookmark-\(UUID().uuidString).jpg")
        try Data([1]).write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        // When
        let bookmark = try store.createBookmark(for: fileURL)
        let resolved = try store.resolveBookmark(bookmark)

        // Then
        #expect(resolved.url.resolvingSymlinksInPath() == fileURL.resolvingSymlinksInPath())
        #expect(resolved.isStale == false)
    }

    @Test("损坏书签无法解析")
    func rejectsCorruptBookmarkData() throws {
        // Given
        let suiteName = makeSuiteName(suffix: "corrupt")
        let defaults = try makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ActiveWallpaperBookmarkStore(defaults: defaults)
        var didThrow = false

        // When
        do {
            _ = try store.resolveBookmark(Data([0, 1, 2, 3]))
        } catch {
            didThrow = true
        }

        // Then
        #expect(didThrow)
    }

    private func makeDefaults(suiteName: String) throws -> UserDefaults {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private func makeSuiteName(suffix: String) -> String {
        "com.alcolife.shimu.tests.active-bookmark.\(suffix).\(UUID().uuidString)"
    }
}
