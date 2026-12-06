import AppKit

/// 管理本地时间轮换的时段、游标和下一次检查。
@MainActor
final class BeijingWallpaperSchedule {
    private let stateKey = "beijingWallpaperScheduleState.v1"

    /// 由本地时间边界确定的半开时段。
    nonisolated struct Period: Sendable, Equatable {
        let mode: SystemAppearanceMode
        let start: Date
        let end: Date

        init?(
            containing date: Date,
            lightTime: WallpaperScheduleTime = .defaultLight,
            darkTime: WallpaperScheduleTime = .defaultDark,
            timeZone: TimeZone = .current
        ) {
            guard lightTime != darkTime else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            let today = calendar.startOfDay(for: date)
            let lightFirst = lightTime.minutesSinceMidnight < darkTime.minutesSinceMidnight
            let first = lightFirst ? lightTime : darkTime
            let last = lightFirst ? darkTime : lightTime
            let firstBoundary = first.date(onDayOf: today, timeZone: timeZone)
            let lastBoundary = last.date(onDayOf: today, timeZone: timeZone)
            if date < firstBoundary {
                guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return nil }
                mode = lightFirst ? .dark : .light
                start = last.date(onDayOf: yesterday, timeZone: timeZone)
                end = firstBoundary
            } else if date < lastBoundary {
                mode = lightFirst ? .light : .dark
                start = firstBoundary
                end = lastBoundary
            } else {
                guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return nil }
                mode = lightFirst ? .dark : .light
                start = lastBoundary
                end = first.date(onDayOf: tomorrow, timeZone: timeZone)
            }
        }
    }

    private let defaults: UserDefaults
    private let now: () -> Date
    private let timeZoneProvider: () -> TimeZone
    typealias TimerScheduler = @MainActor (Date, @escaping @MainActor () -> Void) -> (@MainActor () -> Void)
    private let isReadableFile: (URL) -> Bool
    private let workspaceNotificationCenter: NotificationCenter
    private let systemNotificationCenter: NotificationCenter
    private let scheduleTimer: TimerScheduler
    private var cancelTimer: (@MainActor () -> Void)?
    private var wakeObserver: (any NSObjectProtocol)?
    private var clockObserver: (any NSObjectProtocol)?
    private var timeZoneObserver: (any NSObjectProtocol)?
    private var apply: ((Period) async -> BeijingWallpaperScheduleOutcome)?
    private var isApplyingPeriod = false
    private var checkTask: Task<Void, Never>?
    private var needsRecheck = false
    private var retryPeriodStart: Date?
    private var busyRetries = 0
    private var transientRetries = 0
    private static let transientDelays: [TimeInterval] = [15, 60, 300]
    private static let busyDelay: TimeInterval = 10
    private static let maxBusyRetries = 3

    /// 创建调度器，可替换时钟、文件检查、通知中心和单次定时器。
    init(
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init,
        timeZoneProvider: @escaping () -> TimeZone = { .current },
        isReadableFile: @escaping (URL) -> Bool = { FileManager.default.isReadableFile(atPath: $0.path) },
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        systemNotificationCenter: NotificationCenter = .default,
        scheduleTimer: @escaping TimerScheduler = BeijingWallpaperSchedule.liveTimerScheduler
    ) {
        self.defaults = defaults
        self.now = now
        self.timeZoneProvider = timeZoneProvider
        self.isReadableFile = isReadableFile
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.systemNotificationCenter = systemNotificationCenter
        self.scheduleTimer = scheduleTimer
    }

    /// 在主运行循环安装一次性定时器，返回取消操作。
    static func liveTimerScheduler(fireDate: Date, action: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        let timer = Timer(fire: fireDate, interval: 0, repeats: false) { _ in
            MainActor.assumeIsolated { action() }
        }
        RunLoop.main.add(timer, forMode: .common)
        return { timer.invalidate() }
    }

    /// 定时开关的当前值。
    var isEnabled: Bool { BeijingWallpaperSchedulePreference.isEnabled(in: defaults) }

    var lightTime: WallpaperScheduleTime { BeijingWallpaperSchedulePreference.lightTime(in: defaults) }
    var darkTime: WallpaperScheduleTime { BeijingWallpaperSchedulePreference.darkTime(in: defaults) }
    var hasTimeConflict: Bool { lightTime == darkTime }
    var currentPeriod: Period? { period(at: now()) }
    var configuredTimeZone: WallpaperScheduleTimeZone { BeijingWallpaperSchedulePreference.timeZone(in: defaults) }
    var effectiveTimeZone: TimeZone { configuredTimeZone.resolvedTimeZone(systemTimeZone: timeZoneProvider) }

    private func period(at date: Date) -> Period? {
        Period(containing: date, lightTime: lightTime, darkTime: darkTime, timeZone: effectiveTimeZone)
    }

    /// 判断指定时段是否仍需执行。
    func isDue(_ period: Period) -> Bool {
        guard isEnabled, let currentPeriod else { return false }
        return currentPeriod.start == period.start && currentPeriod.mode == period.mode && !hasCompleted(period)
    }

    /// 检查持久化的完成时间。
    func hasCompleted(_ period: Period) -> Bool {
        guard let state = defaults.dictionary(forKey: stateKey),
              state["periodStart"] as? Date == period.start else { return false }
        if let mode = state["periodMode"] as? String { return mode == period.mode.rawValue }
        // 旧版只保存固定北京时间的起点，按旧规则识别它完成的是哪种外观。
        guard let legacyZone = TimeZone(identifier: "Asia/Shanghai") else { return false }
        return Period(containing: period.start, timeZone: legacyZone)?.mode == period.mode
    }

    /// 按图库顺序挑选分组内下一张可读取的壁纸。
    func nextItem(in items: [WallpaperItem], binding: WallpaperAppearanceBinding, mode: SystemAppearanceMode) -> WallpaperItem? {
        let assigned = binding.fileNames(for: mode)
        let candidates = items.filter {
            assigned.contains($0.displayName) && isReadableFile($0.url)
        }
        let previousPath = lastAppliedURL(for: mode)?.path
        guard let index = candidates.firstIndex(where: { $0.url.path == previousPath }) else {
            return candidates.first
        }
        return candidates[(index + 1) % candidates.count]
    }

    /// 同时持久化完成时段与对应分组的游标。
    func record(_ url: URL, for period: Period) {
        var state = defaults.dictionary(forKey: stateKey) ?? [:]
        state["periodStart"] = period.start
        state["periodMode"] = period.mode.rawValue
        state[period.mode.rawValue] = url.path
        defaults.set(state, forKey: stateKey)
    }

    /// 读取指定分组上次由定时任务应用的图片。
    func lastAppliedURL(for mode: SystemAppearanceMode) -> URL? {
        guard let path = defaults.dictionary(forKey: stateKey)?[mode.rawValue] as? String,
              !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path).standardizedFileURL
    }

    /// 按偏好启停监听，启用时立即核对当前时段。
    func syncEnabledState(apply: @escaping (Period) async -> BeijingWallpaperScheduleOutcome) {
        guard isEnabled else { stop(); return }
        self.apply = apply
        guard wakeObserver == nil else { return }
        let refresh: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.requestCheck() }
        }
        wakeObserver = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: refresh
        )
        clockObserver = systemNotificationCenter.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main, using: refresh
        )
        timeZoneObserver = systemNotificationCenter.addObserver(
            forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: refresh
        )
        requestCheck()
    }

    func reschedule() {
        guard isEnabled else { stop(); return }
        guard !hasTimeConflict else {
            cancelTimer?()
            cancelTimer = nil
            resetRetries()
            return
        }
        requestCheck()
    }

    /// 合并同一轮检查期间收到的事件；不并行应用两张壁纸。
    func requestCheck() {
        guard isEnabled, apply != nil else { return }
        if checkTask != nil {
            needsRecheck = true
            return
        }
        checkTask = Task { [weak self] in await self?.runCheckLoop() }
    }

    /// 发起检查。执行回调期间只合并请求，避免回调等待自身。
    func check() async {
        requestCheck()
        if !isApplyingPeriod { await waitUntilIdle() }
    }

    /// 等待已经发起的检查完成，不触发新一轮。
    func waitUntilIdle() async {
        await checkTask?.value
    }

    private func runCheckLoop() async {
        // stop 后可能已经开启另一轮；旧任务不能清除新任务的句柄。
        defer { if !Task.isCancelled { checkTask = nil } }
        repeat {
            guard !Task.isCancelled, isEnabled, let apply else { return }
            needsRecheck = false
            cancelTimer?()
            cancelTimer = nil
            guard let period = currentPeriod else { resetRetries(); return }
            if retryPeriodStart != period.start {
                resetRetries()
                retryPeriodStart = period.start
            }
            isApplyingPeriod = true
            let outcome = isDue(period) ? await apply(period) : .completed
            // A cancelled task may finish after a new session has started.
            guard !Task.isCancelled else { return }
            isApplyingPeriod = false
            guard isEnabled else { return }
            if needsRecheck { continue }
            let date = now()
            guard let latest = self.period(at: date) else { resetRetries(); return }
            let fireDate = latest == period
                ? nextFireDate(after: outcome, at: date, end: period.end)
                : date
            cancelTimer = scheduleTimer(fireDate) { [weak self] in self?.requestCheck() }
        } while needsRecheck
    }

    private func nextFireDate(after outcome: BeijingWallpaperScheduleOutcome, at date: Date, end: Date) -> Date {
        switch outcome {
        case .completed, .blocked, .suspended:
            resetRetries()
            return end
        case .busy:
            guard busyRetries < Self.maxBusyRetries else { return end }
            busyRetries += 1
            return min(end, date.addingTimeInterval(Self.busyDelay))
        case .transientFailure:
            guard transientRetries < Self.transientDelays.count else { return end }
            let delay = Self.transientDelays[transientRetries]
            transientRetries += 1
            return min(end, date.addingTimeInterval(delay))
        }
    }

    private func resetRetries() {
        busyRetries = 0
        transientRetries = 0
        retryPeriodStart = nil
    }

    /// 取消待处理检查与定时器，解除全部通知监听，保留已完成时段。
    func stop() {
        checkTask?.cancel()
        checkTask = nil
        isApplyingPeriod = false
        needsRecheck = false
        apply = nil
        cancelTimer?()
        cancelTimer = nil
        if let wakeObserver { workspaceNotificationCenter.removeObserver(wakeObserver) }
        if let clockObserver { systemNotificationCenter.removeObserver(clockObserver) }
        if let timeZoneObserver { systemNotificationCenter.removeObserver(timeZoneObserver) }
        timeZoneObserver = nil
        wakeObserver = nil
        clockObserver = nil
        resetRetries()
    }

    isolated deinit { stop() }
}
