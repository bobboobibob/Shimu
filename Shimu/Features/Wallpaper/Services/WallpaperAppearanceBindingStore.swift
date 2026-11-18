import Foundation

@MainActor
final class WallpaperAppearanceBindingStore: WallpaperAppearanceBindingStoring {
    private let defaults: UserDefaults
    private let key = "wallpaperAppearanceBinding.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadBinding(for folderURL: URL) -> WallpaperAppearanceBinding {
        guard let bindings = defaults.object(forKey: key) as? [String: [String: String]],
              let entries = bindings[folderKey(for: folderURL)] else {
            return .empty
        }
        return WallpaperAppearanceBinding(
            lightFileName: entries[SystemAppearanceMode.light.rawValue],
            darkFileName: entries[SystemAppearanceMode.dark.rawValue]
        )
    }

    func saveBinding(_ binding: WallpaperAppearanceBinding, for folderURL: URL) {
        var bindings = defaults.object(forKey: key) as? [String: [String: String]] ?? [:]
        var entries: [String: String] = [:]
        for mode in SystemAppearanceMode.allCases {
            if let fileName = binding.fileName(for: mode), !fileName.isEmpty {
                entries[mode.rawValue] = fileName
            }
        }
        bindings[folderKey(for: folderURL)] = entries.isEmpty ? nil : entries
        defaults.set(bindings, forKey: key)
    }

    private func folderKey(for folderURL: URL) -> String {
        folderURL.standardizedFileURL.path
    }
}
