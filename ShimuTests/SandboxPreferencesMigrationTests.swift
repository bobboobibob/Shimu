import Foundation
import Testing
@testable import Shimu

@Suite("沙盒偏好迁移")
@MainActor
struct SandboxPreferencesMigrationTests {
    private func makeDefaults(_ name: String) throws -> (UserDefaults, String) {
        let suiteName = "com.alcolife.shimu.tests.sandbox-migration.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return (defaults, suiteName)
    }

    private func writeLegacyPreferences(_ values: [String: Any]) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "shimu-legacy-\(UUID().uuidString).plist")
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
        try data.write(to: url)
        return url
    }

    @Test("复制旧容器中缺失的偏好并标记完成")
    func copiesMissingValues() throws {
        // Given
        let (defaults, suiteName) = try makeDefaults(#function)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let legacyURL = try writeLegacyPreferences([
            "wallpaperFolderBookmark.v1": Data([1, 2, 3]),
            "wallpaperOrder.v1": ["/tmp/A": ["a.jpg", "b.jpg"]],
        ])
        defer { try? FileManager.default.removeItem(at: legacyURL) }

        // When
        let copiedCount = SandboxPreferencesMigration.migrateIfNeeded(
            defaults: defaults,
            legacyPreferencesURL: legacyURL
        )

        // Then
        #expect(copiedCount == 2)
        #expect(defaults.data(forKey: "wallpaperFolderBookmark.v1") == Data([1, 2, 3]))
        #expect(defaults.dictionary(forKey: "wallpaperOrder.v1") as? [String: [String]] == ["/tmp/A": ["a.jpg", "b.jpg"]])
        #expect(defaults.bool(forKey: SandboxPreferencesMigration.markerKey))
    }

    @Test("不覆盖新位置已有的偏好")
    func keepsExistingValues() throws {
        // Given
        let (defaults, suiteName) = try makeDefaults(#function)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(false, forKey: "wallpaperAppearanceFollowEnabled.v1")
        let legacyURL = try writeLegacyPreferences(["wallpaperAppearanceFollowEnabled.v1": true])
        defer { try? FileManager.default.removeItem(at: legacyURL) }

        // When
        let copiedCount = SandboxPreferencesMigration.migrateIfNeeded(
            defaults: defaults,
            legacyPreferencesURL: legacyURL
        )

        // Then
        #expect(copiedCount == 0)
        #expect(defaults.bool(forKey: "wallpaperAppearanceFollowEnabled.v1") == false)
    }

    @Test("迁移只执行一次")
    func migratesOnlyOnce() throws {
        // Given
        let (defaults, suiteName) = try makeDefaults(#function)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let legacyURL = try writeLegacyPreferences(["first": 1])
        defer { try? FileManager.default.removeItem(at: legacyURL) }
        SandboxPreferencesMigration.migrateIfNeeded(defaults: defaults, legacyPreferencesURL: legacyURL)
        let updatedURL = try writeLegacyPreferences(["second": 2])
        defer { try? FileManager.default.removeItem(at: updatedURL) }

        // When
        let copiedCount = SandboxPreferencesMigration.migrateIfNeeded(
            defaults: defaults,
            legacyPreferencesURL: updatedURL
        )

        // Then
        #expect(copiedCount == 0)
        #expect(defaults.object(forKey: "second") == nil)
    }

    @Test("旧容器不存在时直接标记完成")
    func marksDoneWithoutLegacyFile() throws {
        // Given
        let (defaults, suiteName) = try makeDefaults(#function)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let missingURL = FileManager.default.temporaryDirectory.appending(path: "missing-\(UUID().uuidString).plist")

        // When
        let copiedCount = SandboxPreferencesMigration.migrateIfNeeded(
            defaults: defaults,
            legacyPreferencesURL: missingURL
        )

        // Then
        #expect(copiedCount == 0)
        #expect(defaults.bool(forKey: SandboxPreferencesMigration.markerKey))
    }

    @Test("旧容器无法解析时下次启动重试")
    func retriesAfterUnreadableFile() throws {
        // Given
        let (defaults, suiteName) = try makeDefaults(#function)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let corruptURL = FileManager.default.temporaryDirectory.appending(path: "corrupt-\(UUID().uuidString).plist")
        try Data("not a plist".utf8).write(to: corruptURL)
        defer { try? FileManager.default.removeItem(at: corruptURL) }

        // When
        let copiedCount = SandboxPreferencesMigration.migrateIfNeeded(
            defaults: defaults,
            legacyPreferencesURL: corruptURL
        )

        // Then
        #expect(copiedCount == 0)
        #expect(defaults.bool(forKey: SandboxPreferencesMigration.markerKey) == false)
    }
}
