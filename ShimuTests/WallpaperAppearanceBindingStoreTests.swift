import Foundation
import Testing
@testable import Shimu

@Suite("壁纸外观绑定存储")
@MainActor
struct WallpaperAppearanceBindingStoreTests {
    private let legacyKey = "wallpaperAppearanceBinding.v1"
    private let key = "wallpaperAppearanceBinding.v2"
    private let folder = URL(fileURLWithPath: "/tmp/Shimu/Wallpapers", isDirectory: true)
    private let otherFolder = URL(fileURLWithPath: "/tmp/Shimu/Other", isDirectory: true)

    @Test("保存后读回多张壁纸与上次使用记录")
    func roundTripsMultipleWallpapers() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let binding = WallpaperAppearanceBinding.fixture(
            lightFileNames: ["day-1.jpg", "day-2.jpg"],
            darkFileNames: ["night-1.jpg", "night-2.jpg", "night-3.jpg"],
            lastUsedLightFileName: "day-2.jpg",
            lastUsedDarkFileName: "night-3.jpg"
        )

        // When
        store.saveBinding(binding, for: folder)

        // Then
        #expect(store.loadBinding(for: folder) == binding)
    }

    @Test("按文件夹隔离绑定")
    func isolatesFolders() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)

        // When
        store.saveBinding(.fixture(lightFileNames: ["day.jpg"]), for: folder)

        // Then
        #expect(store.loadBinding(for: otherFolder) == .empty)
    }

    @Test("清空绑定只移除目标文件夹")
    func clearsOnlyTargetFolder() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let binding = WallpaperAppearanceBinding.fixture(lightFileNames: ["day.jpg", "noon.jpg"])
        store.saveBinding(binding, for: folder)
        store.saveBinding(binding, for: otherFolder)

        // When
        store.saveBinding(.empty, for: folder)

        // Then
        #expect(store.loadBinding(for: folder) == .empty)
        #expect(store.loadBinding(for: otherFolder) == binding)
    }

    @Test("同一张壁纸可以同时归属两种外观")
    func allowsSharedWallpaper() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)

        // When
        store.saveBinding(.fixture(lightFileNames: ["both.jpg"], darkFileNames: ["both.jpg"]), for: folder)

        // Then
        #expect(store.loadBinding(for: folder).modes(boundTo: "both.jpg") == [.light, .dark])
    }

    @Test("损坏数据安全回退")
    func ignoresCorruptedStorage() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        defaults.set("not-data", forKey: key)
        defaults.set("not-a-dictionary", forKey: legacyKey)

        // When
        let binding = store.loadBinding(for: folder)

        // Then
        #expect(binding == .empty)
    }

    @Test("文件夹路径标准化后命中相同记录")
    func standardizesFolderPath() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let alternate = URL(fileURLWithPath: "/tmp/Shimu//Wallpapers/", isDirectory: true)

        // When
        store.saveBinding(.fixture(darkFileNames: ["night.jpg"]), for: alternate)

        // Then
        #expect(store.loadBinding(for: folder).fileNames(for: .dark) == ["night.jpg"])
    }

    @Test("读取旧版单张绑定并转为该外观唯一且上次使用的壁纸")
    func migratesLegacyBinding() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        defaults.set(
            [folder.standardizedFileURL.path: ["light": "day.jpg", "dark": "night.jpg"]],
            forKey: legacyKey
        )

        // When
        let binding = store.loadBinding(for: folder)

        // Then
        #expect(binding == .fixture(
            lightFileNames: ["day.jpg"],
            darkFileNames: ["night.jpg"],
            lastUsedLightFileName: "day.jpg",
            lastUsedDarkFileName: "night.jpg"
        ))
    }

    @Test("保存后只移除该文件夹的旧版记录")
    func removesOnlyTargetLegacyEntry() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let folderPath = folder.standardizedFileURL.path
        let otherPath = otherFolder.standardizedFileURL.path
        defaults.set(
            [folderPath: ["light": "day.jpg"], otherPath: ["dark": "night.jpg"]],
            forKey: legacyKey
        )

        // When
        store.saveBinding(.empty, for: folder)

        // Then
        #expect(store.loadBinding(for: folder) == .empty)
        let legacy = defaults.dictionary(forKey: legacyKey) as? [String: [String: String]]
        #expect(legacy?[folderPath] == nil)
        #expect(legacy?[otherPath] == ["dark": "night.jpg"])
    }

    @Test("新格式记录优先于旧版记录")
    func prefersCurrentFormat() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        store.saveBinding(.fixture(lightFileNames: ["new.jpg"]), for: folder)
        defaults.set([folder.standardizedFileURL.path: ["light": "old.jpg"]], forKey: legacyKey)

        // When
        let binding = store.loadBinding(for: folder)

        // Then
        #expect(binding == .fixture(lightFileNames: ["new.jpg"]))
    }
}
