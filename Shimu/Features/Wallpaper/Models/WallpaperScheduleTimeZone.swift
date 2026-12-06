import Foundation

nonisolated enum WallpaperScheduleTimeZone: Sendable, Equatable, Hashable {
    case system
    case custom(String)

    init(storedIdentifier: String?) {
        let trimmed = storedIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let id = Self.canonicalIdentifier(trimmed)
        self = !id.isEmpty && TimeZone(identifier: id) != nil ? .custom(id) : .system
    }

    static func canonicalIdentifier(_ id: String) -> String {
        switch id {
        case "UTC": "GMT"
        case "Asia/Calcutta": "Asia/Kolkata"
        default: id
        }
    }

    var storedIdentifier: String {
        switch self {
        case .system: ""
        case .custom(let id): id
        }
    }

    func resolvedTimeZone(systemTimeZone: () -> TimeZone = { .current }) -> TimeZone {
        switch self {
        case .system: systemTimeZone()
        case .custom(let id): TimeZone(identifier: id) ?? systemTimeZone()
        }
    }

    static func utcOffsetLabel(for zone: TimeZone, at date: Date = .now) -> String {
        let seconds = zone.secondsFromGMT(for: date)
        guard seconds != 0 else { return "UTC" }
        let minutes = abs(seconds) / 60
        let hours = "UTC\(seconds > 0 ? "+" : "-")\(minutes / 60)"
        return minutes.isMultiple(of: 60) ? hours : hours + String(format: ":%02d", minutes % 60)
    }
}
