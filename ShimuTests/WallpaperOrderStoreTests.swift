import Foundation
import Testing
@testable import Shimu

@Suite("壁纸顺序存储")
@MainActor
struct WallpaperOrderStoreTests {
    @Test("同一文件夹保存后可读取顺序")
    func savesAndLoadsOrder() throws {
        // Given
        let defaults = try makeDefaults(named: "save-load")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.order.save-load") }
        let store = WallpaperOrderStore(defaults: defaults)
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)

        // When
        store.saveOrder(["three.jpg", "one.jpg", "two.jpg"], for: folderURL)

        // Then
        #expect(store.loadOrder(for: folderURL) == ["three.jpg", "one.jpg", "two.jpg"])
    }

    @Test("不同文件夹的顺序互不覆盖")
    func isolatesOrdersByFolder() throws {
        // Given
        let defaults = try makeDefaults(named: "folder-isolation")
        defer {
            defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.order.folder-isolation")
        }
        let store = WallpaperOrderStore(defaults: defaults)
        let firstFolderURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondFolderURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)

        // When
        store.saveOrder(["b.jpg", "a.jpg"], for: firstFolderURL)
        store.saveOrder(["two.png", "one.png"], for: secondFolderURL)

        // Then
        #expect(store.loadOrder(for: firstFolderURL) == ["b.jpg", "a.jpg"])
        #expect(store.loadOrder(for: secondFolderURL) == ["two.png", "one.png"])
    }

    @Test("再次保存只替换目标文件夹顺序")
    func replacesOnlyTargetFolderOrder() throws {
        // Given
        let defaults = try makeDefaults(named: "replace-one")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.order.replace-one") }
        let store = WallpaperOrderStore(defaults: defaults)
        let firstFolderURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondFolderURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        store.saveOrder(["a.jpg", "b.jpg"], for: firstFolderURL)
        store.saveOrder(["one.png", "two.png"], for: secondFolderURL)

        // When
        store.saveOrder(["b.jpg", "a.jpg"], for: firstFolderURL)

        // Then
        #expect(store.loadOrder(for: firstFolderURL) == ["b.jpg", "a.jpg"])
        #expect(store.loadOrder(for: secondFolderURL) == ["one.png", "two.png"])
    }

    @Test("重复文件名只保留第一次出现位置")
    func removesDuplicateFileNames() throws {
        // Given
        let defaults = try makeDefaults(named: "deduplicate")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.order.deduplicate") }
        let store = WallpaperOrderStore(defaults: defaults)
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)

        // When
        store.saveOrder(["b.jpg", "a.jpg", "b.jpg", "c.jpg", "a.jpg"], for: folderURL)

        // Then
        #expect(store.loadOrder(for: folderURL) == ["b.jpg", "a.jpg", "c.jpg"])
    }

    @Test("损坏存储安全回退为无顺序")
    func ignoresCorruptedStoredValue() throws {
        // Given
        let defaults = try makeDefaults(named: "corrupted")
        defer { defaults.removePersistentDomain(forName: "com.alcolife.shimu.tests.order.corrupted") }
        defaults.set("not-a-dictionary", forKey: "wallpaperOrder.v1")
        let store = WallpaperOrderStore(defaults: defaults)
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)

        // When
        let order = store.loadOrder(for: folderURL)

        // Then
        #expect(order == nil)
    }

    private func makeDefaults(named name: String) throws -> UserDefaults {
        let suiteName = "com.alcolife.shimu.tests.order.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
