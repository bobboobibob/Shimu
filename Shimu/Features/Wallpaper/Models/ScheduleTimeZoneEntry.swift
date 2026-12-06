import Foundation

nonisolated struct ScheduleTimeZoneEntry: Identifiable, Sendable, Hashable {
    let timeZone: TimeZone
    let displayName: String
    let isCommon: Bool
    let searchTokens: String

    var id: String { timeZone.identifier }
    var regionSubtitle: String { id }

    func utcOffsetLabel(at date: Date = .now) -> String {
        WallpaperScheduleTimeZone.utcOffsetLabel(for: timeZone, at: date)
    }

    func compactButtonLabel(at date: Date = .now) -> String {
        id == "GMT" ? "UTC" : menuLabel(at: date)
    }

    func menuLabel(at date: Date = .now) -> String {
        "\(displayName) (\(utcOffsetLabel(at: date)))"
    }
}
