import Foundation

/// 控制是否按北京时间（08:00 浅色 / 21:30 深色）定时切换系统外观与壁纸。
nonisolated enum BeijingWallpaperSchedulePreference {
    static let key = "beijingWallpaperScheduleEnabled.v1"
    static let defaultValue = false

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }
}
