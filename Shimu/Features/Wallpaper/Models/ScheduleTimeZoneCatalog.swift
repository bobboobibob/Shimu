import Foundation

nonisolated enum ScheduleTimeZoneCatalog: Sendable {
    private static let chinese = Locale(identifier: "zh_Hans")
    private static let commonDefinitions = [
        ("Asia/Shanghai", "北京", "上海 中国 北京时间 beijing shanghai china cst"),
        ("Asia/Hong_Kong", "香港", "香港时间 hkt"),
        ("Asia/Taipei", "台北", "臺北 台湾 臺灣 taiwan cst"),
        ("Asia/Tokyo", "东京", "東京 日本 japan jst"),
        ("Asia/Singapore", "新加坡", "sgt"),
        ("Asia/Seoul", "首尔", "韩国 korea kst"),
        ("Europe/London", "伦敦", "英国 uk bst gmt"),
        ("Europe/Paris", "巴黎", "法国 france cet cest"),
        ("America/New_York", "纽约", "美国 美东 est edt"),
        ("America/Los_Angeles", "洛杉矶", "美国 美西 pst pdt"),
        ("Australia/Sydney", "悉尼", "澳大利亚 aest aedt"),
        ("GMT", "协调世界时", "utc gmt 格林威治 世界标准时间")
    ]

    static let allEntries: [ScheduleTimeZoneEntry] = {
        // ICU 的 VVV 返回当地语言的城市名，通用时区名可能只返回「太平洋时间」。
        let city = DateFormatter()
        city.locale = chinese
        city.dateFormat = "VVV"
        let english = Locale(identifier: "en_US")
        let reference = Date.now
        let identifiers = Set(TimeZone.knownTimeZoneIdentifiers.map(WallpaperScheduleTimeZone.canonicalIdentifier))
        let entries = identifiers.compactMap { id -> (entry: ScheduleTimeZoneEntry, offset: Int)? in
            guard let zone = TimeZone(identifier: id) else { return nil }
            let preset = commonDefinitions.first { $0.0 == id }
            city.timeZone = zone
            let localizedCity = city.string(from: reference)
            let name = preset?.1 ?? localizedCity
            let names = [TimeZone.NameStyle.generic, .standard, .daylightSaving].compactMap {
                zone.localizedName(for: $0, locale: chinese)
            }
            let abbreviations = [TimeZone.NameStyle.shortStandard, .shortDaylightSaving].compactMap {
                zone.localizedName(for: $0, locale: english)
            }
            let aliases = id == "Asia/Kolkata" ? "Asia/Calcutta" : ""
            let keywords = [id, id.replacingOccurrences(of: "_", with: " "), name, localizedCity, preset?.2 ?? "", aliases]
            let tokens = (keywords + names + abbreviations).joined(separator: " ").lowercased()
            let entry = ScheduleTimeZoneEntry(timeZone: zone, displayName: name, isCommon: preset != nil, searchTokens: tokens)
            let standardOffset = zone.secondsFromGMT(for: reference) - Int(zone.daylightSavingTimeOffset(for: reference))
            return (entry, standardOffset)
        }
        return entries.sorted { lhs, rhs in
            if lhs.offset != rhs.offset { return lhs.offset < rhs.offset }
            if lhs.entry.isCommon != rhs.entry.isCommon { return lhs.entry.isCommon }
            return (lhs.entry.displayName, lhs.entry.id) < (rhs.entry.displayName, rhs.entry.id)
        }.map(\.entry)
    }()

    private static let byIdentifier = Dictionary(uniqueKeysWithValues: allEntries.map { ($0.id, $0) })
    static let commonEntries = commonDefinitions.compactMap { byIdentifier[$0.0] }
    private static let searchOrder = commonEntries + allEntries.filter { !$0.isCommon }

    static func entry(for identifier: String) -> ScheduleTimeZoneEntry? {
        byIdentifier[WallpaperScheduleTimeZone.canonicalIdentifier(identifier)]
    }

    static func systemButtonLabel(for timeZone: TimeZone = .current, at date: Date = .now) -> String {
        "跟随系统 (\(WallpaperScheduleTimeZone.utcOffsetLabel(for: timeZone, at: date)))"
    }

    static func systemDescription(for timeZone: TimeZone = .current, at date: Date = .now) -> String {
        let offset = WallpaperScheduleTimeZone.utcOffsetLabel(for: timeZone, at: date)
        if timeZone.identifier == "GMT" { return offset }
        let name = entry(for: timeZone.identifier)?.displayName ?? timeZone.localizedName(for: .shortGeneric, locale: chinese)
        guard let name, name != offset else { return offset }
        return "\(name) \(offset)"
    }

    static func systemMenuLabel(for timeZone: TimeZone = .current, at date: Date = .now) -> String {
        "跟随系统（当前：\(systemDescription(for: timeZone, at: date))）"
    }

    static func matchesSystemOption(query: String, timeZone: TimeZone = .current, at date: Date = .now) -> Bool {
        let text = "跟随系统 本地 system local " + (entry(for: timeZone.identifier)?.searchTokens ?? timeZone.identifier.lowercased())
        return matches(query.lowercased().split(whereSeparator: \.isWhitespace), text: text, zone: timeZone, date: date)
    }

    static func search(_ query: String, at date: Date = .now) -> [ScheduleTimeZoneEntry] {
        let tokens = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return allEntries }
        return searchOrder.filter { matches(tokens, text: $0.searchTokens, zone: $0.timeZone, date: date) }
    }

    private static func matches(_ tokens: [Substring], text: String, zone: TimeZone, date: Date) -> Bool {
        tokens.allSatisfy { token in
            if token.hasPrefix("+") || token.hasPrefix("-") || token.hasPrefix("utc+") || token.hasPrefix("utc-") {
                let offset = WallpaperScheduleTimeZone.utcOffsetLabel(for: zone, at: date).lowercased()
                return offset == token || offset.dropFirst(3) == token
            }
            return text.contains(token)
        }
    }
}
