import Foundation
import Testing
@testable import Shimu

@MainActor
@Suite("本地定时轮换与外观联动")
struct BeijingWallpaperScheduleTests {
    private final class Fixture {
        let suite = UUID().uuidString
        let defaults: UserDefaults
        let schedule: BeijingWallpaperSchedule
        let folder = URL(fileURLWithPath: "/virtual/wallpapers")
        let items: [WallpaperItem]
        let applier = DesktopWallpaperApplyingSpyingStub()
        let library = WallpaperLibraryLoadingSpyingStub()
        let appearance = SystemAppearanceServicingSpyingStub()
        let explanation = AppearanceAutomationExplanationStoringSpyingStub()
        var suspended: Bool {
            get { environment.suspended }
            set { environment.suspended = newValue }
        }
        var screensMatch: Bool {
            get { environment.screensMatch }
            set { environment.screensMatch = newValue }
        }
        let model: ShimuAppModel
        private final class Environment {
            var suspended = false
            var screensMatch = true
        }
        private let environment = Environment()

        init(selected: Int? = nil, instant: String = "2026-11-28T09:00:00+08:00") {
            defaults = UserDefaults(suiteName: suite)!
            defaults.set(true, forKey: BeijingWallpaperSchedulePreference.key)
            let date = ISO8601DateFormatter().date(from: instant)!
            schedule = BeijingWallpaperSchedule(
                defaults: defaults, now: { date },
                timeZoneProvider: { TimeZone(identifier: "Asia/Shanghai")! }, isReadableFile: { _ in true },
                workspaceNotificationCenter: NotificationCenter(), systemNotificationCenter: NotificationCenter(),
                scheduleTimer: { _, _ in {} }
            )
            let directory = folder
            items = ["浅一.jpg", "浅二.jpg", "深.jpg", "自由.jpg"].map {
                .fixture(url: directory.appendingPathComponent($0))
            }
            library.appearanceBindingToReturn = .fixture(
                lightFileNames: [items[0].displayName, items[1].displayName],
                darkFileNames: [items[2].displayName], lastUsedLightFileName: items[1].displayName
            )
            library.selectResultToReturn = .loaded(folderName: "图库", items: items)
            library.restoreResultToReturn = library.selectResultToReturn
            explanation.hasExplained = true
            let loadedItems = items
            let selectedURL = selected.map { loadedItems[$0].url }
            let env = environment
            model = ShimuAppModel(
                wallpaperApplier: applier, resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
                wallpaperLibrary: library, systemAppearance: appearance, appearanceExplanationStore: explanation,
                wallpaperSchedule: schedule, isScheduleSuspended: { env.suspended },
                screensMatchWallpaper: { _ in env.screensMatch }, selectedWallpaperURL: selectedURL
            )
        }

        func loadLibrary() async { await model.selectWallpaperFolder(at: folder) }
        func run() async -> BeijingWallpaperScheduleOutcome {
            guard let period = schedule.currentPeriod else { return .blocked }
            return await model.applyScheduledWallpaper(for: period)
        }

        isolated deinit { defaults.removePersistentDomain(forName: suite) }
    }

    @Test("日间轮换保留手动选图记忆，重复触发只写一次")
    func independentMemory() async {
        // Given
        let f = Fixture()
        await f.loadLibrary()
        let binding = f.model.appearanceBindings
        f.appearance.currentModeToReturn = .dark
        // When
        #expect(await f.run() == .completed)
        #expect(await f.run() == .completed)
        // Then
        #expect(f.appearance.setModeCalls == [.light])
        #expect(f.applier.applyCalls == [f.items[0].url])
        #expect(f.model.appearanceBindings == binding)
        #expect(f.library.persistedAppearanceBindings.isEmpty)
    }

    @Test("未完成首次说明或权限被拒只显示定时提示", arguments: [true, false])
    func permission(explained: Bool) async {
        // Given
        let f = Fixture()
        await f.loadLibrary()
        f.explanation.hasExplained = explained
        f.appearance.currentModeToReturn = .dark
        f.appearance.setModeErrorToThrow = .permissionDenied
        // When
        #expect(await f.run() == .blocked)
        // Then
        #expect(f.model.scheduledFailureMessage != nil)
        #expect(f.model.appearanceError == nil && f.model.failedAppearanceMode == nil)
        #expect(f.model.pendingAppearanceMode == nil && !f.model.isShowingAppearancePermissionExplanation)
        #expect(f.applier.applyCalls.isEmpty)
    }

    @Test("缺少图库或缺少分组时给出对应提示")
    func missingConfiguration() async {
        // Given
        let f = Fixture()
        // When / Then
        #expect(await f.run() == .blocked)
        #expect(f.model.scheduledFailureMessage?.contains("文件夹") == true)
        f.library.appearanceBindingToReturn = .empty
        await f.loadLibrary()
        #expect(await f.run() == .blocked)
        #expect(f.model.scheduledFailureMessage?.contains("用于浅色外观") == true)
    }

    @Test("重新勾选壁纸后立即从阻断恢复")
    func assignmentRecovers() async {
        // Given
        let f = Fixture()
        f.library.appearanceBindingToReturn = .empty
        await f.loadLibrary()
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(f.model.scheduledFailureMessage != nil)
        // When
        f.model.setAppearanceAssignment(true, for: f.items[1], mode: .light)
        await f.schedule.waitUntilIdle()
        // Then
        #expect(f.applier.applyCalls == [f.items[1].url])
        #expect(f.model.scheduledFailureMessage == nil)
    }

    @Test("手动外观授权成功后恢复定时")
    func authorizationRecovers() async throws {
        // Given
        let f = Fixture()
        let period = try #require(f.schedule.currentPeriod)
        await f.loadLibrary()
        f.appearance.currentModeToReturn = .dark
        f.explanation.hasExplained = false
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        // When
        await f.model.requestAppearanceChange(.light)
        await f.model.confirmAppearanceAutomationExplanation()
        await f.schedule.waitUntilIdle()
        // Then
        #expect(f.schedule.hasCompleted(period))
        #expect(f.model.scheduledFailureMessage == nil)
    }

    @Test("同图全屏一致才跳过写入", arguments: [true, false])
    func sameWallpaper(matches: Bool) async throws {
        // Given
        let f = Fixture(selected: 0)
        let period = try #require(f.schedule.currentPeriod)
        f.screensMatch = matches
        await f.loadLibrary()
        // When
        #expect(await f.run() == .completed)
        // Then
        #expect(f.applier.applyCalls == (matches ? [] : [f.items[0].url]))
        #expect(f.schedule.hasCompleted(period))
    }

    @Test("值守期间暂缓，退出后按当前时段补切")
    func standby() async throws {
        // Given
        let f = Fixture()
        let period = try #require(f.schedule.currentPeriod)
        f.suspended = true
        await f.loadLibrary()
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(await f.run() == .suspended)
        #expect(f.applier.applyCalls.isEmpty && f.appearance.setModeCalls.isEmpty)
        #expect(!f.schedule.hasCompleted(period))
        // When
        f.suspended = false
        f.model.checkWallpaperScheduleIfNeeded()
        await f.schedule.waitUntilIdle()
        // Then
        #expect(f.applier.applyCalls == [f.items[0].url])
    }

    @Test("忙时不覆盖排队的手动请求")
    func busy() async throws {
        // Given
        let f = Fixture()
        let period = try #require(f.schedule.currentPeriod)
        await f.loadLibrary()
        let gate = AsyncGate()
        f.applier.applyHandler = { _ in await gate.wait(); return .success }
        let manual = Task { await f.model.applyWallpaper(at: f.items[1].url) }
        await gate.waitUntilOccupied()
        await f.model.applyWallpaper(at: f.items[3].url)
        // When
        #expect(await f.run() == .busy)
        await gate.open()
        await manual.value
        // Then
        #expect(f.applier.applyCalls == [f.items[1].url, f.items[3].url])
        #expect(!f.schedule.hasCompleted(period))
    }

    @Test("写入中关闭开关或开始值守不落盘", arguments: [true, false])
    func interrupted(disable: Bool) async throws {
        // Given
        let f = Fixture()
        let period = try #require(f.schedule.currentPeriod)
        await f.loadLibrary()
        let gate = AsyncGate()
        f.applier.applyHandler = { _ in await gate.wait(); return .success }
        let applying = Task { await f.run() }
        await gate.waitUntilOccupied()
        // When
        if disable {
            f.defaults.set(false, forKey: BeijingWallpaperSchedulePreference.key)
            f.model.syncWallpaperSchedule()
        } else {
            f.suspended = true
        }
        await gate.open()
        // Then
        #expect(await applying.value == (disable ? .completed : .suspended))
        #expect(!f.schedule.hasCompleted(period))
        #expect(f.model.scheduledFailureMessage == nil)
    }

    @Test("重启时读取不到桌面则恢复选中态，已读到的手动选择优先", arguments: [nil, 3] as [Int?])
    func restoresSelection(selected: Int?) async throws {
        // Given
        let f = Fixture(selected: selected)
        let period = try #require(f.schedule.currentPeriod)
        f.schedule.record(f.items[0].url, for: period)
        // When
        await f.model.restoreWallpaperLibraryIfNeeded()
        // Then
        #expect(f.model.selectedWallpaperURL == f.items[selected ?? 0].url)
        #expect(f.applier.applyCalls.isEmpty)
    }

    @Test("退出期间外观变化仍执行原有启动跟随")
    func followsOfflineAppearance() async throws {
        // Given
        let f = Fixture(selected: 0)
        let period = try #require(f.schedule.currentPeriod)
        f.schedule.record(f.items[0].url, for: period)
        f.appearance.currentModeToReturn = .dark
        // When
        await f.model.restoreWallpaperLibraryIfNeeded()
        // Then
        #expect(f.applier.applyCalls == [f.items[2].url])
    }

    @Test("启动补切失败时保留原有启动跟随")
    func fallbackOnDenial() async throws {
        // Given
        let f = Fixture()
        let period = try #require(f.schedule.currentPeriod)
        f.appearance.currentModeToReturn = .dark
        f.appearance.setModeErrorToThrow = .permissionDenied
        // When
        await f.model.restoreWallpaperLibraryIfNeeded()
        // Then
        #expect(f.applier.applyCalls == [f.items[2].url])
        #expect(f.model.appearanceError == nil && f.model.scheduledFailureMessage != nil)
        #expect(!f.schedule.hasCompleted(period))
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(f.appearance.setModeCalls == [.light])
    }

    @Test("关闭开关清理定时提示并保留手动功能")
    func disabled() async {
        // Given
        let f = Fixture()
        #expect(await f.run() == .blocked)
        // When
        f.defaults.set(false, forKey: BeijingWallpaperSchedulePreference.key)
        f.model.syncWallpaperSchedule()
        await f.loadLibrary()
        #expect(await f.run() == .completed)
        // Then
        #expect(f.applier.applyCalls.isEmpty)
        #expect(f.model.scheduledFailureMessage == nil)
        await f.model.applyWallpaper(at: f.items[1].url)
        #expect(f.applier.applyCalls == [f.items[1].url])
    }

    @Test("从北京切换到纽约立即应用深色外观和壁纸")
    func switchTimeZone() async {
        let f = Fixture(instant: "2026-11-28T05:00:00Z")
        f.appearance.currentModeToReturn = .dark
        await f.loadLibrary()
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(f.appearance.setModeCalls == [.light])
        f.appearance.currentModeToReturn = .light
        f.defaults.set("America/New_York", forKey: BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
        f.model.rescheduleWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(f.appearance.setModeCalls == [.light, .dark])
        #expect(f.applier.applyCalls == [f.items[0].url, f.items[2].url])
    }

    @Test("冲突清除调度失败，解除后立即应用新的深色时段")
    func recoverFromConflict() async throws {
        let f = Fixture()
        f.model.syncWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        #expect(f.model.scheduledFailureMessage != nil)
        f.defaults.set(480, forKey: BeijingWallpaperSchedulePreference.darkMinutesKey)
        f.model.rescheduleWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        await f.loadLibrary()
        #expect(f.model.scheduledFailureMessage == nil)
        #expect(f.applier.applyCalls.isEmpty)
        f.defaults.set(1200, forKey: BeijingWallpaperSchedulePreference.lightMinutesKey)
        f.model.rescheduleWallpaperSchedule()
        await f.schedule.waitUntilIdle()
        let period = try #require(f.schedule.currentPeriod)
        #expect(period.mode == .dark)
        #expect(f.schedule.hasCompleted(period))
        #expect(f.applier.applyCalls == [f.items[2].url])
    }
}
