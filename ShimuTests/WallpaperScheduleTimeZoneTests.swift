import Foundation
import Testing
@testable import Shimu

@Suite("自定义定时切换时区模型与目录")
struct WallpaperScheduleTimeZoneTests {
    @Test("空值和无效标识跟随系统", arguments: [nil, "", "  ", "Mars/Olympus"] as [String?])
    func fallback(identifier: String?) {
        let choice = WallpaperScheduleTimeZone(storedIdentifier: identifier)
        #expect(choice == .system)
        #expect(choice.storedIdentifier.isEmpty)
        #expect(choice.resolvedTimeZone { .gmt } == .gmt)
    }

    @Test("存储标识往返", arguments: [(" Asia/Shanghai ", "Asia/Shanghai"), ("UTC", "GMT"), ("Asia/Calcutta", "Asia/Kolkata")])
    func roundTrip(input: String, expected: String) {
        let choice = WallpaperScheduleTimeZone(storedIdentifier: input)
        #expect(choice == .custom(expected))
        #expect(choice.storedIdentifier == expected)
        #expect(choice.resolvedTimeZone().identifier == expected)
    }

    @Test("含夏令时和半小时的偏移", arguments: [
        ("GMT", 1, "UTC"), ("Asia/Shanghai", 1, "UTC+8"), ("Asia/Kolkata", 1, "UTC+5:30"),
        ("America/Los_Angeles", 1, "UTC-8"), ("America/Los_Angeles", 7, "UTC-7")
    ])
    func offset(id: String, month: Int, expected: String) throws {
        let zone = try #require(TimeZone(identifier: id))
        let date = try #require(ISO8601DateFormatter().date(from: "2026-0\(month)-15T12:00:00Z"))
        #expect(WallpaperScheduleTimeZone.utcOffsetLabel(for: zone, at: date) == expected)
    }

    @Test("独立偏好域读写")
    func preference() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(BeijingWallpaperSchedulePreference.timeZone(in: defaults) == .system)
        defaults.set("Asia/Tokyo", forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        #expect(BeijingWallpaperSchedulePreference.timeZone(in: defaults) == .custom("Asia/Tokyo"))
        defaults.set("Mars/Olympus", forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        #expect(BeijingWallpaperSchedulePreference.timeZone(in: defaults) == .system)
    }

    @Test("完整目录和常用项无重复，系统标识可回查")
    func coverage() {
        let common = ScheduleTimeZoneCatalog.commonEntries
        let ids = ScheduleTimeZoneCatalog.allEntries.map(\.id)
        #expect(common.count == 12 && Set(common.map(\.id)).count == 12)
        #expect(Set(ids).count == ids.count)
        #expect(Set(ids) == Set(TimeZone.knownTimeZoneIdentifiers.map(WallpaperScheduleTimeZone.canonicalIdentifier)))
        #expect(TimeZone.knownTimeZoneIdentifiers.allSatisfy { ScheduleTimeZoneCatalog.entry(for: $0) != nil })
    }

    @Test("按城市、缩写和偏移检索", arguments: [
        ("北京", "Asia/Shanghai"), ("beijing", "Asia/Shanghai"), ("shanghai", "Asia/Shanghai"),
        ("+8", "Asia/Shanghai"), ("UTC+8", "Asia/Shanghai"), ("洛杉矶", "America/Los_Angeles"),
        ("los angeles", "America/Los_Angeles"), ("PST", "America/Los_Angeles"), ("JST", "Asia/Tokyo"),
        ("utc", "GMT"), ("gmt", "GMT"), ("+5:30", "Asia/Kolkata"), ("kolkata", "Asia/Kolkata"),
        ("calcutta", "Asia/Kolkata"), ("温哥华", "America/Vancouver")
    ])
    func search(query: String, id: String) {
        let entries = ScheduleTimeZoneCatalog.search(query, at: Date(timeIntervalSince1970: 1_768_478_400))
        #expect(entries.contains { $0.id == id })
        if id == "Asia/Shanghai" { #expect(entries.first?.id == id) }
    }

    @Test("时区偏移按检索日期变化，支持多词元")
    func seasonalSearch() throws {
        let format = ISO8601DateFormatter()
        let winter = try #require(format.date(from: "2026-01-12T00:00:00Z"))
        let summer = try #require(format.date(from: "2026-07-12T00:00:00Z"))
        #expect(ScheduleTimeZoneCatalog.search("los angeles utc-8", at: winter).count == 1)
        #expect(ScheduleTimeZoneCatalog.search("los angeles utc-8", at: summer).isEmpty)
        #expect(ScheduleTimeZoneCatalog.search("不存在的时区xyz").isEmpty)
        let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        for query in ["跟随", "系统", "本地", "system", "local", "+8", "北京"] {
            #expect(ScheduleTimeZoneCatalog.matchesSystemOption(query: query, timeZone: zone, at: winter))
        }
    }
}
