import Foundation

/// Copies preferences left in the former App Sandbox container into the unsandboxed defaults domain.
///
/// Builds up to 0.1.0 ran sandboxed, so their folder bookmark, wallpaper order and appearance bindings
/// live in `~/Library/Containers/<bundle id>/Data/Library/Preferences`. Without this one-time copy the
/// unsandboxed app would start with an empty library.
enum SandboxPreferencesMigration {
    static let markerKey = "sandboxPreferencesMigrated.v1"

    static var legacyPreferencesURL: URL? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        return URL.homeDirectory.appending(
            path: "Library/Containers/\(bundleID)/Data/Library/Preferences/\(bundleID).plist"
        )
    }

    /// Returns the number of copied keys. Existing values are never overwritten.
    /// The marker is only set once the legacy file was read or is known to be absent,
    /// so a transient read failure is retried on the next launch.
    @discardableResult
    static func migrateIfNeeded(
        defaults: UserDefaults = .standard,
        legacyPreferencesURL: URL? = legacyPreferencesURL,
        fileManager: FileManager = .default
    ) -> Int {
        guard !defaults.bool(forKey: markerKey) else { return 0 }
        guard let legacyPreferencesURL,
              fileManager.fileExists(atPath: legacyPreferencesURL.path) else {
            defaults.set(true, forKey: markerKey)
            return 0
        }
        guard let data = try? Data(contentsOf: legacyPreferencesURL),
              let legacy = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any] else {
            return 0
        }

        var copiedCount = 0
        for (key, value) in legacy where key != markerKey && defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
            copiedCount += 1
        }
        defaults.set(true, forKey: markerKey)
        return copiedCount
    }
}
