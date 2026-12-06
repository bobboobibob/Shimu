import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class ShimuAppModel {
    private(set) var selectedWallpaperURL: URL?
    private(set) var isApplyingWallpaper = false
    private(set) var wallpaperLibraryState: WallpaperLibraryState = .noFolder
    private(set) var appearanceBindings: WallpaperAppearanceBinding = .empty
    private(set) var scheduledFailureMessage: String?
    private(set) var automaticFollowFailure: WallpaperPresentationError?
    private(set) var systemAppearanceMode: SystemAppearanceMode?
    private(set) var appearanceError: SystemAppearanceError?
    private(set) var pendingAppearanceMode: SystemAppearanceMode?
    private(set) var failedAppearanceMode: SystemAppearanceMode?
    private(set) var isChangingAppearance = false
    var isShowingAppearancePermissionExplanation = false
    var presentedError: WallpaperPresentationError?
    var isPresentingError: Bool {
        get { presentedError != nil }
        set {
            if !newValue {
                presentedError = nil
            }
        }
    }
    var isGlobalSystemWriteInProgress: Bool {
        isApplyingWallpaper || isChangingAppearance
    }
    var canRefreshWallpaperLibrary: Bool {
        guard wallpaperLibrary != nil, !isGlobalSystemWriteInProgress else { return false }

        return switch wallpaperLibraryState {
        case .loaded, .empty, .failed(.enumerationFailed):
            true
        case .noFolder,
             .loading,
             .permissionLost,
             .failed(.bookmarkCreationFailed),
             .failed(.serviceUnavailable):
            false
        }
    }

    @ObservationIgnored private let wallpaperApplier: any DesktopWallpaperApplying
    @ObservationIgnored private let isScheduleSuspended: @MainActor () -> Bool
    @ObservationIgnored private let screensMatchWallpaper: @MainActor (URL) -> Bool
    @ObservationIgnored private let wallpaperSchedule: BeijingWallpaperSchedule?
    @ObservationIgnored private let resourceAccess: any SecurityScopedResourceAccessing
    @ObservationIgnored private let wallpaperLibrary: (any WallpaperLibraryLoading)?
    @ObservationIgnored let thumbnailService: WallpaperThumbnailService
    @ObservationIgnored private let systemAppearance: (any SystemAppearanceServicing)?
    @ObservationIgnored private let appearanceExplanationStore: (any AppearanceAutomationExplanationStoring)?
    @ObservationIgnored private let appearanceAnnouncer: (any AppearanceChangeAnnouncing)?
    @ObservationIgnored private let appearanceObserver: (any SystemAppearanceObserving)?
    @ObservationIgnored private let isAppearanceFollowEnabled: @MainActor () -> Bool
    @ObservationIgnored private var hasRestoredWallpaperLibrary = false
    @ObservationIgnored private var wallpaperLibraryRequestID = 0
    @ObservationIgnored private var pendingWallpaperRequest: WallpaperRequest?
    @ObservationIgnored private var lastHandledAppearanceMode: SystemAppearanceMode?
    @ObservationIgnored private var appearanceFollowTask: Task<Void, Never>?

    private enum WallpaperRequest {
        case manual(URL)
        case appearance(SystemAppearanceMode, isUserInitiated: Bool)
    }

    init(
        wallpaperApplier: any DesktopWallpaperApplying,
        resourceAccess: any SecurityScopedResourceAccessing,
        wallpaperLibrary: (any WallpaperLibraryLoading)? = nil,
        thumbnailService: WallpaperThumbnailService = WallpaperThumbnailService(),
        systemAppearance: (any SystemAppearanceServicing)? = nil,
        appearanceExplanationStore: (any AppearanceAutomationExplanationStoring)? = nil,
        appearanceAnnouncer: (any AppearanceChangeAnnouncing)? = nil,
        appearanceObserver: (any SystemAppearanceObserving)? = nil,
        isAppearanceFollowEnabled: @escaping @MainActor () -> Bool = {
            WallpaperAppearanceFollowPreference.isEnabled()
        },
        wallpaperSchedule: BeijingWallpaperSchedule? = nil,
        isScheduleSuspended: @escaping @MainActor () -> Bool = { false },
        screensMatchWallpaper: @escaping @MainActor (URL) -> Bool = { _ in true },
        selectedWallpaperURL: URL? = nil
    ) {
        self.isScheduleSuspended = isScheduleSuspended
        self.screensMatchWallpaper = screensMatchWallpaper
        self.wallpaperSchedule = wallpaperSchedule
        self.wallpaperApplier = wallpaperApplier
        self.resourceAccess = resourceAccess
        self.wallpaperLibrary = wallpaperLibrary
        self.thumbnailService = thumbnailService
        self.systemAppearance = systemAppearance
        self.appearanceExplanationStore = appearanceExplanationStore
        self.appearanceAnnouncer = appearanceAnnouncer
        self.appearanceObserver = appearanceObserver
        self.isAppearanceFollowEnabled = isAppearanceFollowEnabled
        self.selectedWallpaperURL = selectedWallpaperURL
    }

    /// - Parameter isAllSpacesSuspended: True while something else is reconfiguring the displays; the
    ///   all-Spaces fan-out restarts WallpaperAgent and must wait until that is over.
    static func live(
        isAllSpacesSuspended: @escaping @MainActor () -> Bool = { false },
        isScheduleSuspended: @escaping @MainActor () -> Bool = { false }
    ) -> ShimuAppModel {
        #if DEBUG
        if let scenario = ShimuUITestConfiguration.scenario {
            return uiTestModel(scenario: scenario)
        }
        #endif

        let resourceAccess = LiveSecurityScopedResourceAccess()
        let wallpaperOrderStore = WallpaperOrderStore()
        let wallpaperLibrary = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStore(),
            bookmarkClient: LiveWallpaperFolderBookmarkClient(),
            resourceAccess: resourceAccess,
            enumerator: LiveWallpaperFileEnumerator(),
            orderStore: wallpaperOrderStore,
            bindingStore: WallpaperAppearanceBindingStore()
        )
        let baseWallpaperApplier = DesktopWallpaperService(client: LiveDesktopWallpaperClient())
        let spaceSynchronizedApplier = SpaceSynchronizedDesktopWallpaperService(
            wallpaper: baseWallpaperApplier,
            bookmarkStore: ActiveWallpaperBookmarkStore(),
            resourceAccess: resourceAccess,
            notificationCenter: NSWorkspace.shared.notificationCenter,
            notificationName: NSWorkspace.activeSpaceDidChangeNotification,
            isSynchronizationEnabled: {
                WallpaperSpaceSynchronizationPreference.isEnabled()
            }
        )
        spaceSynchronizedApplier.start()
        // Outermost on purpose: Space-synchronization re-applies must not rewrite the store on every switch.
        let wallpaperApplier = AllSpacesDesktopWallpaperService(
            wallpaper: spaceSynchronizedApplier,
            allSpaces: LiveWallpaperAllSpacesService(),
            isEnabled: {
                !ShimuRuntimeEnvironment.isHostingUnitTests
                    && !isAllSpacesSuspended()
                    && WallpaperAllSpacesPreference.isEnabled()
            }
        )
        let systemAppearance = SystemAppearanceService(runner: LiveAppleScriptRunner())
        let thumbnailService = WallpaperThumbnailService()
        let schedule = ShimuRuntimeEnvironment.isHostingUnitTests ? nil : BeijingWallpaperSchedule()
        // A completed period is not replayed at startup. Restore the card selection from the desktop.
        let currentWallpaper = schedule?.isEnabled == true
            ? currentDesktopWallpaperURL()
            : nil
        return ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: resourceAccess,
            wallpaperLibrary: wallpaperLibrary,
            thumbnailService: thumbnailService,
            systemAppearance: systemAppearance,
            appearanceExplanationStore: AppearanceAutomationExplanationStore(),
            appearanceAnnouncer: LiveAppearanceChangeAnnouncer(),
            appearanceObserver: LiveSystemAppearanceObserver(),
            wallpaperSchedule: schedule,
            isScheduleSuspended: isScheduleSuspended,
            screensMatchWallpaper: { url in
                let screens = NSScreen.screens
                return !screens.isEmpty && screens.allSatisfy {
                    NSWorkspace.shared.desktopImageURL(for: $0)?.standardizedFileURL == url
                }
            },
            selectedWallpaperURL: currentWallpaper
        )
    }

    func applyWallpaper(at url: URL) async {
        await applyWallpaper(.manual(url))
    }

    private static func currentDesktopWallpaperURL() -> URL? {
        if let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen) {
            return url.standardizedFileURL
        }
        return NSScreen.screens.lazy.compactMap {
            NSWorkspace.shared.desktopImageURL(for: $0)?.standardizedFileURL
        }.first
    }

    /// 同步定时开关；关闭时释放监听并清除提示。
    func syncWallpaperSchedule() {
        guard let wallpaperSchedule else { return }
        if !wallpaperSchedule.isEnabled || wallpaperSchedule.hasTimeConflict { scheduledFailureMessage = nil }
        wallpaperSchedule.syncEnabledState { [weak self] period in
            await self?.applyScheduledWallpaper(for: period) ?? .completed
        }
    }

    func rescheduleWallpaperSchedule() {
        syncWallpaperSchedule()
        guard let wallpaperSchedule, wallpaperSchedule.isEnabled else { return }
        wallpaperSchedule.reschedule()
    }

    /// 图库、外观权限或值守状态变化后重新判断当前时段。
    func checkWallpaperScheduleIfNeeded() {
        wallpaperSchedule?.requestCheck()
    }

    /// 定时写入与手动写入互斥；忙时保留排队的手动选择。
    func applyScheduledWallpaper(for period: BeijingWallpaperSchedule.Period) async -> BeijingWallpaperScheduleOutcome {
        guard let wallpaperSchedule, wallpaperSchedule.isEnabled else {
            scheduledFailureMessage = nil
            return .completed
        }
        guard wallpaperSchedule.isDue(period), !Task.isCancelled else { return .completed }
        guard !isScheduleSuspended() else { return .suspended }
        guard !isGlobalSystemWriteInProgress else { return .busy }
        isApplyingWallpaper = true
        let outcome = await applyScheduledPeriod(period, schedule: wallpaperSchedule)
        isApplyingWallpaper = false
        if let pending = pendingWallpaperRequest {
            pendingWallpaperRequest = nil
            await applyWallpaper(pending)
        }
        return outcome
    }

    private func applyWallpaper(_ request: WallpaperRequest) async {
        guard !isApplyingWallpaper else {
            pendingWallpaperRequest = request
            return
        }

        isApplyingWallpaper = true

        var manualURLOnScreen: URL?
        var nextRequest: WallpaperRequest? = request
        while let currentRequest = nextRequest {
            pendingWallpaperRequest = nil
            if let appliedURL = await applyWallpaperRequest(currentRequest) {
                if case .manual = currentRequest {
                    manualURLOnScreen = appliedURL
                } else {
                    manualURLOnScreen = nil
                }
            }
            nextRequest = pendingWallpaperRequest
        }
        isApplyingWallpaper = false
        if let manualURLOnScreen {
            await switchAppearance(toMatchWallpaperAt: manualURLOnScreen)
        }
    }

    private func applyWallpaperRequest(_ request: WallpaperRequest) async -> URL? {
        let url: URL
        let isAutomatic: Bool
        switch request {
        case .manual(let selectedURL):
            url = selectedURL
            isAutomatic = false
        case .appearance(let mode, let isUserInitiated):
            // Appearance, preference, and selection can all change while this request is queued.
            guard mode == systemAppearanceMode,
                  let boundURL = boundWallpaperURL(for: mode),
                  boundURL != selectedWallpaperURL?.standardizedFileURL else { return nil }
            url = boundURL
            isAutomatic = !isUserInitiated
        }

        if !isAutomatic { presentedError = nil }
        await Task.yield()
        let failure = await applySingleWallpaper(at: url)
        if failure == nil {
            recordAppearanceUsage(of: url)
        }
        if isAutomatic {
            automaticFollowFailure = failure
        } else if let failure {
            presentedError = failure
        }
        return failure == nil ? url : nil
    }

    private func applyScheduledPeriod(
        _ period: BeijingWallpaperSchedule.Period,
        schedule: BeijingWallpaperSchedule
    ) async -> BeijingWallpaperScheduleOutcome {
        let items: [WallpaperItem]
        switch wallpaperLibraryState {
        case .loading: return .busy
        case .loaded(_, let loadedItems): items = loadedItems
        case .empty: items = []
        case .noFolder:
            scheduledFailureMessage = "请先在时幕菜单中选择壁纸文件夹。"
            return .blocked
        case .permissionLost:
            scheduledFailureMessage = "请在时幕菜单中重新选择壁纸文件夹，恢复访问权限。"
            return .blocked
        case .failed(let error):
            scheduledFailureMessage = error.message
            return .blocked
        }
        guard let item = schedule.nextItem(in: items, binding: appearanceBindings, mode: period.mode) else {
            let group = period.mode == .light ? "用于浅色外观" : "用于深色外观"
            scheduledFailureMessage = "当前分组没有可用壁纸。请在壁纸库中右键一张图片，勾选「\(group)」。"
            return .blocked
        }
        guard let systemAppearance else {
            scheduledFailureMessage = SystemAppearanceError.executionFailed.message
            return .blocked
        }
        do {
            systemAppearanceMode = try systemAppearance.currentMode()
            if systemAppearanceMode != period.mode {
                guard appearanceExplanationStore?.hasExplained == true else {
                    scheduledFailureMessage = "首次切换系统外观需要授权，请先在时幕菜单中手动切换一次外观。"
                    return .blocked
                }
                try setSystemAppearance(period.mode, using: systemAppearance)
            }
        } catch {
            let failure = mappedAppearanceError(error)
            scheduledFailureMessage = failure.message
            return failure == .permissionDenied ? .blocked : .transientFailure
        }

        let alreadyApplied = selectedWallpaperURL?.standardizedFileURL == item.url && screensMatchWallpaper(item.url)
        let failure = alreadyApplied ? nil : await applySingleWallpaper(at: item.url)
        guard !Task.isCancelled, schedule.isDue(period) else {
            if !schedule.isEnabled { scheduledFailureMessage = nil }
            return .completed
        }
        guard !isScheduleSuspended() else { return .suspended }
        scheduledFailureMessage = failure?.message
        if failure != nil { return .transientFailure }
        schedule.record(item.url, for: period)
        return .completed
    }

    private func applySingleWallpaper(at url: URL) async -> WallpaperPresentationError? {
        let startedAccess = resourceAccess.startAccessing(url)
        guard startedAccess || FileManager.default.isReadableFile(atPath: url.path) else {
            return .fileAccessDenied
        }
        defer {
            if startedAccess {
                resourceAccess.stopAccessing(url)
            }
        }

        let result = await wallpaperApplier.applyWallpaper(at: url)
        switch result {
        case .success:
            selectedWallpaperURL = url
            return nil
        default:
            return WallpaperPresentationError(result: result)
        }
    }

    func presentFileSelectionError(for error: any Error) {
        let error = error as NSError
        guard !(error.domain == NSCocoaErrorDomain && error.code == NSUserCancelledError) else {
            return
        }
        presentedError = .fileSelectionFailed
    }

    func dismissError() {
        presentedError = nil
    }

    func restoreWallpaperLibraryIfNeeded() async {
        guard !hasRestoredWallpaperLibrary, let wallpaperLibrary else { return }
        hasRestoredWallpaperLibrary = true
        let requestID = beginWallpaperLibraryRequest()
        let state = await wallpaperLibrary.restoreFolder()
        finishWallpaperLibraryRequest(state, requestID: requestID)
        guard requestID == wallpaperLibraryRequestID, case .loaded = state else { return }
        await refreshSystemAppearance()
        guard requestID == wallpaperLibraryRequestID, appearanceError == nil else { return }
        if let wallpaperSchedule, wallpaperSchedule.isEnabled, let period = wallpaperSchedule.currentPeriod {
            if wallpaperSchedule.isDue(period) {
                // Start through the scheduler so a failed startup attempt also observes its retry budget.
                syncWallpaperSchedule()
                await wallpaperSchedule.waitUntilIdle()
                guard wallpaperSchedule.isDue(period), !isScheduleSuspended(),
                      !isGlobalSystemWriteInProgress else { return }
            } else if wallpaperSchedule.hasCompleted(period), systemAppearanceMode == period.mode {
                if selectedWallpaperURL == nil,
                   let lastURL = wallpaperSchedule.lastAppliedURL(for: period.mode),
                   case .loaded(_, let items) = wallpaperLibraryState,
                   items.contains(where: { $0.url == lastURL }) {
                    selectedWallpaperURL = lastURL
                }
                // Preserve an actual manual choice, including a wallpaper outside the bound group.
                if selectedWallpaperURL != nil { return }
            }
        }
        if requestID == wallpaperLibraryRequestID, let mode = systemAppearanceMode {
            await applyBoundWallpaper(for: mode, isUserInitiated: false)
        }
    }

    func selectWallpaperFolder(at url: URL) async {
        guard let wallpaperLibrary else {
            wallpaperLibraryState = .failed(.serviceUnavailable)
            return
        }
        hasRestoredWallpaperLibrary = true
        let requestID = beginWallpaperLibraryRequest()
        let state = await wallpaperLibrary.selectFolder(at: url)
        finishWallpaperLibraryRequest(state, requestID: requestID)
        if requestID == wallpaperLibraryRequestID { checkWallpaperScheduleIfNeeded() }
    }

    func refreshWallpaperLibrary() async {
        guard canRefreshWallpaperLibrary, let wallpaperLibrary else { return }
        let requestID = beginWallpaperLibraryRequest()
        let state = await wallpaperLibrary.restoreFolder()
        finishWallpaperLibraryRequest(state, requestID: requestID)
        if requestID == wallpaperLibraryRequestID { checkWallpaperScheduleIfNeeded() }
    }

    func moveWallpaper(
        id: WallpaperItem.ID,
        relativeTo targetID: WallpaperItem.ID,
        placement: WallpaperMovePlacement
    ) {
        guard !isGlobalSystemWriteInProgress,
              let wallpaperLibrary,
              case .loaded(let folderName, let items) = wallpaperLibraryState
        else {
            return
        }

        let sourceID = id.standardizedFileURL
        let destinationID = targetID.standardizedFileURL
        guard sourceID != destinationID,
              let sourceIndex = items.firstIndex(where: { $0.id == sourceID })
        else {
            return
        }

        var reorderedItems = items
        let movedItem = reorderedItems.remove(at: sourceIndex)
        guard let targetIndex = reorderedItems.firstIndex(where: { $0.id == destinationID }) else {
            return
        }

        let insertionIndex = placement == .before ? targetIndex : targetIndex + 1
        reorderedItems.insert(movedItem, at: insertionIndex)
        guard reorderedItems != items else { return }

        wallpaperLibraryState = .loaded(folderName: folderName, items: reorderedItems)
        wallpaperLibrary.persistOrder(reorderedItems)
    }

    func setAppearanceAssignment(
        _ isAssigned: Bool,
        for item: WallpaperItem,
        mode: SystemAppearanceMode
    ) {
        guard !isGlobalSystemWriteInProgress,
              case .loaded(_, let items) = wallpaperLibraryState,
              items.contains(where: { $0.id == item.id }) else { return }

        var updatedBindings = appearanceBindings
        updatedBindings.setFileName(item.displayName, isAssigned: isAssigned, for: mode)
        if isAssigned, selectedWallpaperURL?.standardizedFileURL == item.url {
            // The wallpaper on screen was just assigned, so switching back should return to it.
            updatedBindings.recordUsage(of: item.displayName)
        }
        commitAppearanceBindings(updatedBindings)
        if isAssigned { checkWallpaperScheduleIfNeeded() }
    }

    func boundModes(for item: WallpaperItem) -> Set<SystemAppearanceMode> {
        appearanceBindings.modes(boundTo: item.displayName)
    }

    private func recordAppearanceUsage(of url: URL) {
        guard case .loaded(_, let items) = wallpaperLibraryState,
              let item = items.first(where: { $0.url == url.standardizedFileURL }) else { return }

        var updatedBindings = appearanceBindings
        updatedBindings.recordUsage(of: item.displayName)
        commitAppearanceBindings(updatedBindings)
    }

    private func commitAppearanceBindings(_ updatedBindings: WallpaperAppearanceBinding) {
        guard updatedBindings != appearanceBindings else { return }
        appearanceBindings = updatedBindings
        wallpaperLibrary?.persistAppearanceBinding(updatedBindings)
    }

    private func beginWallpaperLibraryRequest() -> Int {
        wallpaperLibraryRequestID += 1
        wallpaperLibraryState = .loading
        return wallpaperLibraryRequestID
    }

    private func finishWallpaperLibraryRequest(
        _ state: WallpaperLibraryState,
        requestID: Int
    ) {
        guard requestID == wallpaperLibraryRequestID else { return }
        wallpaperLibraryState = state
        switch state {
        case .loaded, .empty:
            appearanceBindings = wallpaperLibrary?.loadAppearanceBinding() ?? .empty
        default:
            appearanceBindings = .empty
        }
    }

    func startAppearanceFollowing() {
        appearanceObserver?.start { [weak self] mode in
            guard let self, mode != self.lastHandledAppearanceMode else { return }
            self.lastHandledAppearanceMode = mode
            self.systemAppearanceMode = mode
            self.appearanceError = nil
            self.failedAppearanceMode = nil
            self.appearanceFollowTask = Task { @MainActor [weak self] in
                await self?.applyBoundWallpaper(for: mode, isUserInitiated: false)
            }
        }
    }

    private func applyBoundWallpaper(for mode: SystemAppearanceMode, isUserInitiated: Bool) async {
        guard mode == systemAppearanceMode,
              let url = boundWallpaperURL(for: mode),
              isApplyingWallpaper || url != selectedWallpaperURL?.standardizedFileURL else { return }
        await applyWallpaper(.appearance(mode, isUserInitiated: isUserInitiated))
    }

    private func boundWallpaperURL(for mode: SystemAppearanceMode) -> URL? {
        guard isAppearanceFollowEnabled(),
              case .loaded(_, let items) = wallpaperLibraryState else { return nil }

        let selectedURL = selectedWallpaperURL?.standardizedFileURL
        let currentFileName = items.first(where: { $0.url == selectedURL })?.displayName
        guard let fileName = appearanceBindings.preferredFileName(
            for: mode,
            currentFileName: currentFileName,
            orderedFileNames: items.map(\.displayName)
        ) else { return nil }
        return items.first(where: { $0.displayName == fileName })?.url
    }

    func canApplyBoundWallpaper(for mode: SystemAppearanceMode) -> Bool {
        guard let url = boundWallpaperURL(for: mode) else { return false }
        return url != selectedWallpaperURL?.standardizedFileURL
    }

    private func switchAppearance(toMatchWallpaperAt url: URL) async {
        let wallpaperURL = url.standardizedFileURL
        guard systemAppearance != nil,
              isAppearanceFollowEnabled(),
              selectedWallpaperURL?.standardizedFileURL == wallpaperURL,
              case .loaded(_, let items) = wallpaperLibraryState,
              let item = items.first(where: { $0.url == wallpaperURL }),
              let mode = appearanceBindings.targetAppearance(
                  for: item.displayName,
                  currentMode: systemAppearanceMode
              ) else { return }

        // The chosen wallpaper is already current and recorded as last used for `mode`,
        // so the follow-up bound-wallpaper pass in applyAppearance keeps it instead of writing again.
        await requestAppearanceChange(mode)
    }

    func dismissAutomaticFollowFailure() {
        automaticFollowFailure = nil
    }

    func refreshSystemAppearance() async {
        guard let systemAppearance else { return }

        await Task.yield()
        do {
            let mode = try systemAppearance.currentMode()
            if mode != systemAppearanceMode {
                systemAppearanceMode = mode
            }
            appearanceError = nil
            failedAppearanceMode = nil
        } catch {
            appearanceError = mappedAppearanceError(error)
        }
    }

    func requestAppearanceChange(_ mode: SystemAppearanceMode) async {
        guard mode != systemAppearanceMode else { return }
        guard let appearanceExplanationStore else {
            appearanceError = .executionFailed
            return
        }

        guard appearanceExplanationStore.hasExplained else {
            pendingAppearanceMode = mode
            isShowingAppearancePermissionExplanation = true
            return
        }

        await applyAppearance(mode)
    }

    func confirmAppearanceAutomationExplanation() async {
        isShowingAppearancePermissionExplanation = false
        appearanceExplanationStore?.hasExplained = true
        guard let mode = pendingAppearanceMode else { return }
        pendingAppearanceMode = nil
        await applyAppearance(mode)
    }

    func cancelAppearanceAutomationExplanation() {
        isShowingAppearancePermissionExplanation = false
        pendingAppearanceMode = nil
    }

    func retryAppearanceChange() async {
        if let failedAppearanceMode {
            await applyAppearance(failedAppearanceMode)
        } else {
            await refreshSystemAppearance()
        }
    }

    private func applyAppearance(_ mode: SystemAppearanceMode) async {
        guard !isChangingAppearance, let systemAppearance else { return }
        guard mode != systemAppearanceMode else { return }

        isChangingAppearance = true
        appearanceError = nil
        defer { isChangingAppearance = false }

        await Task.yield()
        do {
            try setSystemAppearance(mode, using: systemAppearance)
            failedAppearanceMode = nil
            await applyBoundWallpaper(for: mode, isUserInitiated: true)
            checkWallpaperScheduleIfNeeded()
        } catch {
            appearanceError = mappedAppearanceError(error)
            failedAppearanceMode = mode
        }
    }

    private func setSystemAppearance(_ mode: SystemAppearanceMode, using service: any SystemAppearanceServicing) throws {
        try service.setMode(mode)
        // The caller owns the wallpaper write for this change. Ignore the matching system notification.
        lastHandledAppearanceMode = mode
        systemAppearanceMode = mode
        appearanceAnnouncer?.announce(mode)
    }

    private func mappedAppearanceError(_ error: any Error) -> SystemAppearanceError {
        error as? SystemAppearanceError ?? .executionFailed
    }

    #if DEBUG
    func waitForAppearanceFollow() async {
        await appearanceFollowTask?.value
    }

    private static func uiTestModel(scenario: String) -> ShimuAppModel {
        let item = WallpaperItem.fixture(
            url: URL(fileURLWithPath: "/tmp/wallpaper-1.jpg")
        )
        let wallpaperApplier = DesktopWallpaperApplyingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "测试壁纸", items: [item])
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .light
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = scenario != "appearanceExplanation"
        let model = ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: resourceAccess,
            wallpaperLibrary: library,
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            appearanceAnnouncer: AppearanceChangeAnnouncingSpyingStub(),
            appearanceObserver: SystemAppearanceObservingSpyingStub()
        )

        model.hasRestoredWallpaperLibrary = true
        model.systemAppearanceMode = .light

        switch scenario {
        case "onboarding":
            model.wallpaperLibraryState = .noFolder
        case "appearanceExplanation":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
        case "appearanceBinding":
            let secondItem = WallpaperItem.fixture(
                url: URL(fileURLWithPath: "/tmp/wallpaper-2.jpg")
            )
            library.appearanceBindingToReturn = .fixture(
                lightFileNames: [item.displayName, secondItem.displayName]
            )
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item, secondItem])
            model.appearanceBindings = library.appearanceBindingToReturn
        case "permissionDenied":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
            appearance.currentModeErrorToThrow = .permissionDenied
            model.appearanceError = .permissionDenied
            model.failedAppearanceMode = .dark
        default:
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
        }
        return model
    }

    #endif
}
