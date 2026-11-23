import Foundation

enum WallpaperAllSpacesPreference {
    static let key = "wallpaperAllSpacesEnabled.v1"
    /// Off by default: it rewrites a private system store and restarts WallpaperAgent.
    static let defaultValue = false

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }
}
