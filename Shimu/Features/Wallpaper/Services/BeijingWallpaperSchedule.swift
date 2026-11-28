import AppKit

/// 管理北京时间轮换的时段、游标和下一次检查。
@MainActor
final class BeijingWallpaperSchedule {
    private let stateKey = "beijingWallpaperScheduleState.v1"

    /// 由北京时间边界确定的半开时段。
    nonisolated struct Period: Sendable, Equatable {
        let mode: SystemAppearanceMode
        let start: Date
        let end: Date

        init(containing date: Date) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
            let today = calendar.startOfDay(for: date)
            let morning = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: today)!
            let evening = calendar.date(bySettingHour: 21, minute: 30, second: 0, of: today)!
            if date < morning {
                mode = .dark
                start = calendar.date(byAdding: .day, value: -1, to: evening)!
                end = morning
            } else if date < evening {
                mode = .light
                start = morning
                end = evening
            } else {
                mode = .dark
                start = evening
                end = calendar.date(byAdding: .day, value: 1, to: morning)!
            }
        }
    }

    private let defaults: UserDefaults
    private let now: () -> Date
    typealias TimerScheduler = @MainActor (Date, @escaping @MainActor () -> Void) -> (@MainActor () -> Void)
    private let isReadableFile: (URL) -> Bool
    private let workspaceNotificationCenter: NotificationCenter
    private let systemNotificationCenter: NotificationCenter
    private let scheduleTimer: TimerScheduler
    private var cancelTimer: (@MainActor () -> Void)?
    private var wakeObserver: (any NSObjectProtocol)?
    private var clockObserver: (any NSObjectProtocol)?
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
        isReadableFile: @escaping (URL) -> Bool = { FileManager.default.isReadableFile(atPath: $0.path) },
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        systemNotificationCenter: NotificationCenter = .default,
        scheduleTimer: @escaping TimerScheduler = BeijingWallpaperSchedule.liveTimerScheduler
    ) {
        self.defaults = defaults
        self.now = now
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

    /// 当前北京时间所属的时段。
    var currentPeriod: Period { Period(containing: now()) }

    /// 判断指定时段是否仍需执行。
    func isDue(_ period: Period) -> Bool {
        isEnabled && period == currentPeriod && !hasCompleted(period)
    }

    /// 检查持久化的完成时间。
    func hasCompleted(_ period: Period) -> Bool {
        defaults.dictionary(forKey: stateKey)?["periodStart"] as? Date == period.start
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
            let period = currentPeriod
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
            let fireDate = Period(containing: date) == period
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
        wakeObserver = nil
        clockObserver = nil
        resetRetries()
    }

    isolated deinit { stop() }
}
