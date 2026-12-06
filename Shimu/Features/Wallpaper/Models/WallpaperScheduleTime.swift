import Foundation

/// 本地时钟的时分，不随日期或时区序列化。
nonisolated struct WallpaperScheduleTime: Sendable, Equatable, Hashable {
    static let minutesPerDay = 24 * 60
    static let defaultLight = Self(hour: 8, minute: 0)
    static let defaultDark = Self(hour: 21, minute: 30)

    let minutesSinceMidnight: Int

    var hour: Int { minutesSinceMidnight / 60 }
    var minute: Int { minutesSinceMidnight % 60 }
    var formattedHHmm: String { String(format: "%02d:%02d", hour, minute) }

    init(minutesSinceMidnight: Int) {
        self.minutesSinceMidnight = (minutesSinceMidnight % Self.minutesPerDay + Self.minutesPerDay) % Self.minutesPerDay
    }

    init(hour: Int, minute: Int) {
        minutesSinceMidnight = min(max(hour, 0), 23) * 60 + min(max(minute, 0), 59)
    }

    init(date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: components.hour ?? 0, minute: components.minute ?? 0)
    }

    /// 仅显示时分的选择器需要包含所有分钟。跳时当天用下一个完整日承载编辑值。
    func dateForPicker(onDayOf reference: Date = Date(), timeZone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        if let day = calendar.dateInterval(of: .day, for: reference), day.duration < 24 * 60 * 60 {
            return date(onDayOf: day.end, timeZone: timeZone)
        }
        return date(onDayOf: reference, timeZone: timeZone)
    }

    func date(onDayOf referenceDate: Date = Date(), timeZone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.startOfDay(for: referenceDate)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            ?? calendar.nextDate(after: day, matching: DateComponents(hour: hour, minute: minute, second: 0),
                                 matchingPolicy: .nextTimePreservingSmallerComponents)
            ?? day.addingTimeInterval(TimeInterval(minutesSinceMidnight * 60))
    }
}
