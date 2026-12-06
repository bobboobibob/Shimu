import AppKit
import Testing
@testable import Shimu

@MainActor
@Suite("本地定时调度")
struct BeijingWallpaperScheduleCoreTests {
    private final class Fixture {
        let suite = UUID().uuidString
        let defaults: UserDefaults
        let workspace = NotificationCenter()
        let system = NotificationCenter()
        var now = Date(timeIntervalSince1970: 1_795_820_400)
        var timeZone = TimeZone(identifier: "Asia/Shanghai")!
        var dates: [Date] = []
        var cancellations = 0
        var fire: (() -> Void)?
        lazy var schedule = BeijingWallpaperSchedule(
            defaults: defaults, now: { [unowned self] in now },
            timeZoneProvider: { [unowned self] in timeZone },
            isReadableFile: { $0.lastPathComponent != "missing.jpg" },
            workspaceNotificationCenter: workspace, systemNotificationCenter: system,
            scheduleTimer: { [unowned self] date, action in
                dates.append(date)
                fire = action
                return { [weak self] in
                    self?.cancellations += 1
                    self?.fire = nil
                }
            }
        )

        init() {
            defaults = UserDefaults(suiteName: suite)!
            defaults.set(true, forKey: BeijingWallpaperSchedulePreference.key)
        }

        isolated deinit { defaults.removePersistentDomain(forName: suite) }
    }

    @Test("北京时间的早晚边界与凌晨归属", arguments: [
        ("2026-11-28T07:59:59+08:00", "2026-11-27T21:30:00+08:00", "dark"),
        ("2026-11-28T08:00:00+08:00", "2026-11-28T08:00:00+08:00", "light"),
        ("2026-11-28T21:29:59+08:00", "2026-11-28T08:00:00+08:00", "light"),
        ("2026-11-28T21:30:00+08:00", "2026-11-28T21:30:00+08:00", "dark"),
        ("2026-07-01T17:00:00-07:00", "2026-07-02T08:00:00+08:00", "light")
    ])
    func boundary(instant: String, start: String, mode: String) throws {
        // Given
        let format = ISO8601DateFormatter()
        let date = try #require(format.date(from: instant))
        // When
        let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let period = try #require(BeijingWallpaperSchedule.Period(containing: date, timeZone: zone))
        // Then
        #expect(period.mode.rawValue == mode)
        #expect(period.start == format.date(from: start))
        #expect(period.end > date)
    }

    @Test("按图库顺序轮换并跳过不可读文件")
    func rotation() throws {
        // Given
        let f = Fixture()
        let schedule = f.schedule
        let items = ["first.jpg", "missing.jpg", "next.jpg"].map {
            WallpaperItem.fixture(url: URL(fileURLWithPath: "/virtual/" + $0))
        }
        let binding = WallpaperAppearanceBinding.fixture(lightFileNames: Set(items.map(\.displayName)))
        let date = try #require(ISO8601DateFormatter().date(from: "2026-11-28T08:00:00+08:00"))
        let period = try #require(BeijingWallpaperSchedule.Period(containing: date, timeZone: f.timeZone))
        // When
        schedule.record(items[0].url, for: period)
        // Then
        #expect(schedule.nextItem(in: items, binding: binding, mode: .light) == items[2])
        #expect(schedule.nextItem(in: items, binding: binding, mode: .dark) == nil)
    }

    @Test("按模式读取上次应用路径")
    func storedURL() throws {
        // Given
        let f = Fixture()
        let url = URL(fileURLWithPath: "/virtual/wall.jpg")
        let p = try #require(f.schedule.currentPeriod)
        // When
        f.schedule.record(url, for: p)
        // Then
        #expect(f.schedule.lastAppliedURL(for: p.mode) == url)
        #expect(f.schedule.hasCompleted(p))
    }

    @Test("完成后等待下一时段")
    func completed() async throws {
        // Given
        let f = Fixture()
        f.schedule.syncEnabledState { _ in .completed }
        // When
        await f.schedule.check()
        // Then
        let period = try #require(f.schedule.currentPeriod)
        #expect(f.dates == [period.end])
    }

    @Test("配置或值守阻断时只预约时段边界", arguments: [BeijingWallpaperScheduleOutcome.blocked, .suspended])
    func blocked(_ outcome: BeijingWallpaperScheduleOutcome) async throws {
        // Given
        let f = Fixture()
        f.schedule.syncEnabledState { _ in outcome }
        // When
        await f.schedule.check()
        // Then
        let period = try #require(f.schedule.currentPeriod)
        #expect(f.dates == [period.end])
    }

    private func verifyRetry(_ outcome: BeijingWallpaperScheduleOutcome, delays: [TimeInterval]) async throws {
        let f = Fixture()
        f.schedule.syncEnabledState { _ in outcome }
        for delay in delays {
            await f.schedule.check()
            let next = try #require(f.dates.last)
            #expect(next == f.now.addingTimeInterval(delay))
            f.now = next
            let fire = try #require(f.fire)
            fire()
        }
        await f.schedule.check()
        let period = try #require(f.schedule.currentPeriod)
        #expect(f.dates.last == period.end)
        #expect(f.dates.count == delays.count + 1)
    }

    @Test("临时失败按三级退避后停止重试")
    func transientFailure() async throws {
        // Given / When / Then
        try await verifyRetry(.transientFailure, delays: [15, 60, 300])
    }

    @Test("全局写入忙时最多重试三次")
    func busy() async throws {
        // Given / When / Then
        try await verifyRetry(.busy, delays: [10, 10, 10])
    }

    @Test("检查中跨过边界立即检查新时段")
    func crossedBoundary() async {
        // Given
        let f = Fixture()
        f.schedule.syncEnabledState { period in
            f.now = period.end.addingTimeInterval(1)
            return .transientFailure
        }
        // When
        await f.schedule.check()
        // Then
        #expect(f.dates == [f.now])
        f.schedule.stop()
    }

    @Test("检查中的多个事件合并为一次复检")
    func coalesces() async {
        // Given
        let f = Fixture()
        let gate = AsyncGate()
        var calls = 0
        f.schedule.syncEnabledState { _ in
            calls += 1
            await gate.wait()
            return .blocked
        }
        await gate.waitUntilOccupied()
        // When
        f.schedule.requestCheck()
        f.schedule.requestCheck()
        await gate.open()
        await f.schedule.waitUntilIdle()
        // Then
        #expect(calls == 2)
        #expect(f.dates.count == 1)
    }

    @Test("在执行回调内请求并等待检查不会等待自身")
    func reentrantCheck() async {
        // Given
        let f = Fixture()
        let schedule = f.schedule
        var calls = 0
        schedule.syncEnabledState { [weak schedule] _ in
            calls += 1
            if calls == 1 { await schedule?.check() }
            return .blocked
        }
        // When
        await schedule.waitUntilIdle()
        // Then
        #expect(calls == 2)
        #expect(f.dates.count == 1)
    }

    @Test("唤醒和校时事件复检，关闭后解除定时与通知")
    func notifications() async {
        // Given
        let f = Fixture()
        var count = 0
        f.schedule.syncEnabledState { _ in count += 1; return .blocked }
        await f.schedule.waitUntilIdle()
        // When
        f.workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        await f.schedule.waitUntilIdle()
        f.system.post(name: .NSSystemClockDidChange, object: nil)
        await f.schedule.waitUntilIdle()
        f.defaults.set(false, forKey: BeijingWallpaperSchedulePreference.key)
        f.schedule.syncEnabledState { _ in Issue.record("关闭后执行了回调"); return .completed }
        f.system.post(name: .NSSystemClockDidChange, object: nil)
        // Then
        #expect(count == 3)
        #expect(f.fire == nil)
        #expect(f.cancellations == 3)
    }

    @Test("自定义时间正序与跨夜", arguments: [
        (435, 1245, "07:14:59", "dark"), (435, 1245, "07:15:00", "light"),
        (435, 1245, "20:44:59", "light"), (435, 1245, "20:45:00", "dark"),
        (1320, 390, "06:29:59", "light"), (1320, 390, "06:30:00", "dark"),
        (1320, 390, "21:59:59", "dark"), (1320, 390, "22:00:00", "light"),
        (1320, 390, "00:00:00", "light")
    ])
    func customBoundary(light: Int, dark: Int, clock: String, mode: String) throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-11-28T" + clock + "+08:00"))
        let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let period = try #require(BeijingWallpaperSchedule.Period(
            containing: date, lightTime: .init(minutesSinceMidnight: light),
            darkTime: .init(minutesSinceMidnight: dark), timeZone: zone
        ))
        #expect(period.mode.rawValue == mode)
        #expect(period.start <= date && date < period.end)
    }

    @Test("夏令时缺失和重复的小时使用真实日历边界", arguments: [
        ("2026-03-08T03:05:00-07:00", 150, "2026-03-08T03:00:00-07:00"),
        ("2026-11-01T01:10:00-08:00", 90, "2026-11-01T01:30:00-07:00")
    ])
    func daylightSaving(instant: String, light: Int, start: String) throws {
        let format = ISO8601DateFormatter()
        let date = try #require(format.date(from: instant))
        let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let period = try #require(BeijingWallpaperSchedule.Period(
            containing: date, lightTime: .init(minutesSinceMidnight: light), timeZone: zone
        ))
        #expect(period.mode == .light)
        #expect(period.start == format.date(from: start))
        #expect(period.end > date)
    }

    @Test("冲突取消已有定时器和回调")
    func conflict() async {
        let f = Fixture()
        var calls = 0
        f.schedule.syncEnabledState { _ in calls += 1; return .completed }
        await f.schedule.waitUntilIdle()
        #expect(f.fire != nil)
        f.defaults.set(BeijingWallpaperSchedulePreference.defaultLightMinutes,
                       forKey: BeijingWallpaperSchedulePreference.darkMinutesKey)
        f.schedule.reschedule()
        await f.schedule.check()
        #expect(f.schedule.currentPeriod == nil)
        #expect(f.fire == nil)
        #expect(calls == 1)
    }

    @Test("修改下一次切换只更新定时器，修改当前时段立即补切")
    func reschedule() async throws {
        let f = Fixture()
        let format = ISO8601DateFormatter()
        f.now = try #require(format.date(from: "2026-11-28T10:00:00+08:00"))
        let schedule = f.schedule
        var modes: [SystemAppearanceMode] = []
        schedule.syncEnabledState { [weak schedule] period in
            modes.append(period.mode)
            schedule?.record(URL(fileURLWithPath: "/virtual/wall.jpg"), for: period)
            return .completed
        }
        await schedule.waitUntilIdle()
        f.defaults.set(22 * 60 + 15, forKey: BeijingWallpaperSchedulePreference.darkMinutesKey)
        schedule.reschedule()
        await schedule.waitUntilIdle()
        #expect(modes == [.light])
        #expect(f.dates.last == format.date(from: "2026-11-28T22:15:00+08:00"))
        f.defaults.set(20 * 60, forKey: BeijingWallpaperSchedulePreference.lightMinutesKey)
        f.defaults.set(9 * 60 + 30, forKey: BeijingWallpaperSchedulePreference.darkMinutesKey)
        schedule.reschedule()
        await schedule.waitUntilIdle()
        #expect(modes == [.light, .dark])
        #expect(f.dates.last == format.date(from: "2026-11-28T20:00:00+08:00"))
    }

    @Test("旧版已完成的时段在互换模式后仍会补切")
    func legacyCompletedPeriod() throws {
        let f = Fixture()
        let format = ISO8601DateFormatter()
        f.now = try #require(format.date(from: "2026-11-28T10:00:00+08:00"))
        let light = try #require(f.schedule.currentPeriod)
        f.defaults.set(["periodStart": light.start], forKey: "beijingWallpaperScheduleState.v1")
        #expect(f.schedule.hasCompleted(light))
        f.defaults.set(1290, forKey: BeijingWallpaperSchedulePreference.lightMinutesKey)
        f.defaults.set(480, forKey: BeijingWallpaperSchedulePreference.darkMinutesKey)
        let dark = try #require(f.schedule.currentPeriod)
        #expect(dark.start == light.start && dark.mode == .dark)
        #expect(f.schedule.isDue(dark))
    }

    @Test("固定时区覆盖系统，系统通知不重复切图，切回跟随后立即重算")
    func fixedTimeZone() async throws {
        let f = Fixture()
        let format = ISO8601DateFormatter()
        f.now = try #require(format.date(from: "2026-11-28T05:00:00Z"))
        f.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        f.defaults.set("Asia/Shanghai", forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        let schedule = f.schedule
        var modes: [SystemAppearanceMode] = []
        schedule.syncEnabledState { [weak schedule] period in
            modes.append(period.mode)
            schedule?.record(URL(fileURLWithPath: "/virtual/wall.jpg"), for: period)
            return .completed
        }
        await schedule.waitUntilIdle()
        let period = try #require(schedule.currentPeriod)
        #expect(schedule.effectiveTimeZone.identifier == "Asia/Shanghai")
        #expect(period.mode == .light)
        #expect(period.start == format.date(from: "2026-11-28T00:00:00Z"))
        #expect(period.end == format.date(from: "2026-11-28T13:30:00Z"))
        #expect(f.dates.last == period.end)
        f.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        f.system.post(name: .NSSystemTimeZoneDidChange, object: nil)
        await schedule.waitUntilIdle()
        #expect(schedule.effectiveTimeZone.identifier == "Asia/Shanghai")
        #expect(modes == [.light] && f.dates.last == period.end)
        f.defaults.set("", forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        schedule.reschedule()
        await schedule.waitUntilIdle()
        #expect(schedule.effectiveTimeZone == f.timeZone)
        #expect(modes == [.light, .dark])
        #expect(f.dates.last == format.date(from: "2026-11-28T08:00:00Z"))
    }

    @Test("显式选择相同系统时区保留完成记录")
    func sameEffectiveZone() async {
        let f = Fixture()
        let schedule = f.schedule
        var calls = 0
        schedule.syncEnabledState { [weak schedule] period in
            calls += 1
            schedule?.record(URL(fileURLWithPath: "/virtual/wall.jpg"), for: period)
            return .completed
        }
        await schedule.waitUntilIdle()
        let boundary = f.dates.last
        f.defaults.set(f.timeZone.identifier, forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        schedule.reschedule()
        await schedule.waitUntilIdle()
        #expect(calls == 1 && f.dates.last == boundary)
    }

    @Test("时区变更重新预约，停止后不再响应")
    func zoneChange() async throws {
        let f = Fixture()
        let format = ISO8601DateFormatter()
        f.now = try #require(format.date(from: "2026-11-28T10:00:00+08:00"))
        var modes: [SystemAppearanceMode] = []
        f.schedule.syncEnabledState { period in modes.append(period.mode); return .completed }
        await f.schedule.waitUntilIdle()
        f.timeZone = try #require(TimeZone(identifier: "UTC"))
        f.system.post(name: .NSSystemTimeZoneDidChange, object: nil)
        await f.schedule.waitUntilIdle()
        #expect(modes == [.light, .dark])
        #expect(f.dates.last == format.date(from: "2026-11-28T08:00:00Z"))
        f.schedule.stop()
        f.system.post(name: .NSSystemTimeZoneDidChange, object: nil)
        await f.schedule.waitUntilIdle()
        #expect(f.dates.count == 2)
        #expect(f.fire == nil)
    }
}
