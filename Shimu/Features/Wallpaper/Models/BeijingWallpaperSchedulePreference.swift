import Foundation

/// 保存本地时区的外观与壁纸切换时间。
nonisolated enum BeijingWallpaperSchedulePreference {
    static let key = "beijingWallpaperScheduleEnabled.v1"
    static let defaultValue = false
    static let lightMinutesKey = "beijingWallpaperScheduleLightMinutes.v1"
    static let darkMinutesKey = "beijingWallpaperScheduleDarkMinutes.v1"
    static let defaultLightMinutes = WallpaperScheduleTime.defaultLight.minutesSinceMidnight
    static let defaultDarkMinutes = WallpaperScheduleTime.defaultDark.minutesSinceMidnight

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }

    static func lightTime(in defaults: UserDefaults = .standard) -> WallpaperScheduleTime {
        guard defaults.object(forKey: lightMinutesKey) != nil else { return .defaultLight }
        return WallpaperScheduleTime(minutesSinceMidnight: defaults.integer(forKey: lightMinutesKey))
    }

    static func darkTime(in defaults: UserDefaults = .standard) -> WallpaperScheduleTime {
        guard defaults.object(forKey: darkMinutesKey) != nil else { return .defaultDark }
        return WallpaperScheduleTime(minutesSinceMidnight: defaults.integer(forKey: darkMinutesKey))
    }

    static func hasTimeConflict(in defaults: UserDefaults = .standard) -> Bool {
        lightTime(in: defaults) == darkTime(in: defaults)
    }
}
