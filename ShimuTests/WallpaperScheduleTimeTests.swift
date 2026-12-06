import Foundation
import Testing
@testable import Shimu

@Suite("自定义定时切换时间模型与偏好")
struct WallpaperScheduleTimeTests {
    @Test func defaultsAndFormatting() {
        #expect(WallpaperScheduleTime.defaultLight.minutesSinceMidnight == 480)
        #expect(WallpaperScheduleTime.defaultLight.formattedHHmm == "08:00")
        #expect(WallpaperScheduleTime.defaultDark.minutesSinceMidnight == 1290)
        #expect(WallpaperScheduleTime.defaultDark.formattedHHmm == "21:30")
    }

    @Test(arguments: [(-1, 1439), (1440, 0), (1500, 60), (0, 0)])
    func normalizes(minutes: Int, expected: Int) {
        #expect(WallpaperScheduleTime(minutesSinceMidnight: minutes).minutesSinceMidnight == expected)
    }

    @Test(arguments: [(-1, -3, 0), (25, 99, 1439), (7, 80, 479)])
    func clamps(hour: Int, minute: Int, expected: Int) {
        #expect(WallpaperScheduleTime(hour: hour, minute: minute).minutesSinceMidnight == expected)
    }

    @Test(arguments: ["Asia/Shanghai", "America/Los_Angeles"])
    func roundTrip(zoneID: String) throws {
        let zone = try #require(TimeZone(identifier: zoneID))
        let day = Date(timeIntervalSince1970: 1_795_820_400)
        for time in [WallpaperScheduleTime(hour: 0, minute: 0), .defaultLight, .defaultDark] {
            let date = time.date(onDayOf: day, timeZone: zone)
            #expect(WallpaperScheduleTime(date: date, timeZone: zone) == time)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            #expect(calendar.isDate(day, inSameDayAs: date))
        }
    }

    @Test func pickerCanEditMissingSpringHour() throws {
        let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let reference = try #require(ISO8601DateFormatter().date(from: "2026-03-08T12:00:00-07:00"))
        let time = WallpaperScheduleTime(hour: 2, minute: 30)
        let date = time.dateForPicker(onDayOf: reference, timeZone: zone)
        #expect(WallpaperScheduleTime(date: date, timeZone: zone) == time)
    }

    @Test func preferences() throws {
        typealias Preference = BeijingWallpaperSchedulePreference
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(Preference.lightTime(in: defaults) == .defaultLight)
        #expect(Preference.darkTime(in: defaults) == .defaultDark)
        #expect(!Preference.hasTimeConflict(in: defaults))
        defaults.set(-1, forKey: Preference.lightMinutesKey)
        defaults.set(1439, forKey: Preference.darkMinutesKey)
        #expect(Preference.lightTime(in: defaults).formattedHHmm == "23:59")
        #expect(Preference.hasTimeConflict(in: defaults))
    }
}
