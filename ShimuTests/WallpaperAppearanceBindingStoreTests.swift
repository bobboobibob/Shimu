import Foundation
import Testing
@testable import Shimu

@Suite("壁纸外观绑定存储")
@MainActor
struct WallpaperAppearanceBindingStoreTests {
    private let key = "wallpaperAppearanceBinding.v1"
    private let folder = URL(fileURLWithPath: "/tmp/Shimu/Wallpapers", isDirectory: true)
    private let otherFolder = URL(fileURLWithPath: "/tmp/Shimu/Other", isDirectory: true)

    @Test("保存后读回浅色壁纸")
    func loadsLightWallpaper() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)

        // When
        store.saveBinding(.fixture(lightFileName: "day.jpg"), for: folder)

        // Then
        #expect(store.loadBinding(for: folder).fileName(for: .light) == "day.jpg")
    }

    @Test("同时读回浅色和深色壁纸")
    func loadsBothModes() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let binding = WallpaperAppearanceBinding.fixture(lightFileName: "day.jpg", darkFileName: "night.jpg")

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
        store.saveBinding(.fixture(lightFileName: "day.jpg"), for: folder)

        // Then
        #expect(store.loadBinding(for: otherFolder) == .empty)
    }

    @Test("同一外观使用最近一次保存的壁纸")
    func replacesBinding() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        store.saveBinding(.fixture(lightFileName: "old.jpg"), for: folder)

        // When
        store.saveBinding(.fixture(lightFileName: "new.jpg"), for: folder)

        // Then
        #expect(store.loadBinding(for: folder).lightFileName == "new.jpg")
    }

    @Test("清空绑定只移除目标文件夹")
    func clearsOnlyTargetFolder() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)
        let binding = WallpaperAppearanceBinding.fixture(lightFileName: "day.jpg")
        store.saveBinding(binding, for: folder)
        store.saveBinding(binding, for: otherFolder)

        // When
        store.saveBinding(.empty, for: folder)

        // Then
        #expect(store.loadBinding(for: folder) == .empty)
        #expect(store.loadBinding(for: otherFolder) == binding)
        let entries = defaults.dictionary(forKey: key)
        #expect(entries?[folder.standardizedFileURL.path] == nil)
    }

    @Test("同一张壁纸可以绑定两种外观")
    func allowsSharedWallpaper() throws {
        // Given
        let suiteName = "com.alcolife.shimu.tests.binding.\(#function)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WallpaperAppearanceBindingStore(defaults: defaults)

        // When
        store.saveBinding(.fixture(lightFileName: "both.jpg", darkFileName: "both.jpg"), for: folder)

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
        defaults.set("not-a-dictionary", forKey: key)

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
        store.saveBinding(.fixture(darkFileName: "night.jpg"), for: alternate)

        // Then
        #expect(store.loadBinding(for: folder).darkFileName == "night.jpg")
    }
}
