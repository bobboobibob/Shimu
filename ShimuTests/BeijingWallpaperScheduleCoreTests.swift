import AppKit
import Testing
@testable import Shimu

@MainActor
@Suite("北京时间定时调度")
struct BeijingWallpaperScheduleCoreTests {
    private final class Fixture {
        let suite = UUID().uuidString
        let defaults: UserDefaults
        let workspace = NotificationCenter()
        let system = NotificationCenter()
        var now = Date(timeIntervalSince1970: 1_795_820_400)
        var dates: [Date] = []
        var cancellations = 0
        var fire: (() -> Void)?
        lazy var schedule = BeijingWallpaperSchedule(
            defaults: defaults, now: { [unowned self] in now },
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
        let period = BeijingWallpaperSchedule.Period(containing: date)
        // Then
        #expect(period.mode.rawValue == mode)
        #expect(period.start == format.date(from: start))
        #expect(period.end > date)
    }

    @Test("按图库顺序轮换并跳过不可读文件")
    func rotation() {
        // Given
        let f = Fixture()
        let schedule = f.schedule
        let items = ["first.jpg", "missing.jpg", "next.jpg"].map {
            WallpaperItem.fixture(url: URL(fileURLWithPath: "/virtual/" + $0))
        }
        let binding = WallpaperAppearanceBinding.fixture(lightFileNames: Set(items.map(\.displayName)))
        let period = BeijingWallpaperSchedule.Period(containing: ISO8601DateFormatter().date(from: "2026-11-28T08:00:00+08:00")!)
        // When
        schedule.record(items[0].url, for: period)
        // Then
        #expect(schedule.nextItem(in: items, binding: binding, mode: .light) == items[2])
        #expect(schedule.nextItem(in: items, binding: binding, mode: .dark) == nil)
    }

    @Test("按模式读取上次应用路径")
    func storedURL() {
        // Given
        let f = Fixture()
        let url = URL(fileURLWithPath: "/virtual/wall.jpg")
        let p = f.schedule.currentPeriod
        // When
        f.schedule.record(url, for: p)
        // Then
        #expect(f.schedule.lastAppliedURL(for: p.mode) == url)
        #expect(f.schedule.hasCompleted(p))
    }

    @Test("完成后等待下一时段")
    func completed() async {
        // Given
        let f = Fixture()
        f.schedule.syncEnabledState { _ in .completed }
        // When
        await f.schedule.check()
        // Then
        #expect(f.dates == [f.schedule.currentPeriod.end])
    }

    @Test("配置或值守阻断时只预约时段边界", arguments: [BeijingWallpaperScheduleOutcome.blocked, .suspended])
    func blocked(_ outcome: BeijingWallpaperScheduleOutcome) async {
        // Given
        let f = Fixture()
        f.schedule.syncEnabledState { _ in outcome }
        // When
        await f.schedule.check()
        // Then
        #expect(f.dates == [f.schedule.currentPeriod.end])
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
        #expect(f.dates.last == f.schedule.currentPeriod.end)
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
}
