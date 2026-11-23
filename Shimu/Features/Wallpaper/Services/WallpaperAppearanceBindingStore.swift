import Foundation

@MainActor
final class WallpaperAppearanceBindingStore: WallpaperAppearanceBindingStoring {
    private let defaults: UserDefaults
    private let key = "wallpaperAppearanceBinding.v2"
    private let legacyKey = "wallpaperAppearanceBinding.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadBinding(for folderURL: URL) -> WallpaperAppearanceBinding {
        let folderKey = folderKey(for: folderURL)
        if let entry = loadEntries()[folderKey] {
            return entry.binding
        }
        return legacyBinding(for: folderKey)
    }

    func saveBinding(_ binding: WallpaperAppearanceBinding, for folderURL: URL) {
        let folderKey = folderKey(for: folderURL)
        var entries = loadEntries()
        entries[folderKey] = binding.isEmpty ? nil : StoredEntry(binding)
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: key)
        // v2 写入成功后才删旧记录，否则清空归属后读取会回落到旧版记录。
        removeLegacyEntry(for: folderKey)
    }

    private func loadEntries() -> [String: StoredEntry] {
        guard let data = defaults.data(forKey: key),
              let entries = try? JSONDecoder().decode([String: StoredEntry].self, from: data) else {
            return [:]
        }
        return entries
    }

    private func legacyBinding(for folderKey: String) -> WallpaperAppearanceBinding {
        guard let legacy = defaults.object(forKey: legacyKey) as? [String: [String: String]],
              let entries = legacy[folderKey] else {
            return .empty
        }
        let light = entries[SystemAppearanceMode.light.rawValue]
        let dark = entries[SystemAppearanceMode.dark.rawValue]
        return WallpaperAppearanceBinding(
            lightFileNames: Set([light].compactMap { $0 }),
            darkFileNames: Set([dark].compactMap { $0 }),
            lastUsedLightFileName: light,
            lastUsedDarkFileName: dark
        )
    }

    private func removeLegacyEntry(for folderKey: String) {
        guard var legacy = defaults.object(forKey: legacyKey) as? [String: [String: String]],
              legacy[folderKey] != nil else { return }
        legacy[folderKey] = nil
        if legacy.isEmpty {
            defaults.removeObject(forKey: legacyKey)
        } else {
            defaults.set(legacy, forKey: legacyKey)
        }
    }

    private func folderKey(for folderURL: URL) -> String {
        folderURL.standardizedFileURL.path
    }
}

private nonisolated struct StoredEntry: Codable {
    var light: [String]
    var dark: [String]
    var lastUsedLight: String?
    var lastUsedDark: String?

    init(_ binding: WallpaperAppearanceBinding) {
        light = binding.lightFileNames.sorted()
        dark = binding.darkFileNames.sorted()
        lastUsedLight = binding.lastUsedLightFileName
        lastUsedDark = binding.lastUsedDarkFileName
    }

    var binding: WallpaperAppearanceBinding {
        WallpaperAppearanceBinding(
            lightFileNames: Set(light),
            darkFileNames: Set(dark),
            lastUsedLightFileName: lastUsedLight,
            lastUsedDarkFileName: lastUsedDark
        )
    }
}
