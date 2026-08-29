import Foundation

enum WallpaperSpaceSynchronizationPreference {
    static let key = "wallpaperSpaceSynchronizationEnabled.v1"
    static let defaultValue = true

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }
}
