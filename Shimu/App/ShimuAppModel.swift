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
    @ObservationIgnored private let resourceAccess: any SecurityScopedResourceAccessing
    @ObservationIgnored private let wallpaperLibrary: (any WallpaperLibraryLoading)?
    @ObservationIgnored let thumbnailService: WallpaperThumbnailService
    @ObservationIgnored private let systemAppearance: (any SystemAppearanceServicing)?
    @ObservationIgnored private let appearanceExplanationStore: (any AppearanceAutomationExplanationStoring)?
    @ObservationIgnored private let appearanceAnnouncer: (any AppearanceChangeAnnouncing)?
    @ObservationIgnored private var hasRestoredWallpaperLibrary = false
    @ObservationIgnored private var wallpaperLibraryRequestID = 0
    @ObservationIgnored private var pendingWallpaperURL: URL?

    init(
        wallpaperApplier: any DesktopWallpaperApplying,
        resourceAccess: any SecurityScopedResourceAccessing,
        wallpaperLibrary: (any WallpaperLibraryLoading)? = nil,
        thumbnailService: WallpaperThumbnailService = WallpaperThumbnailService(),
        systemAppearance: (any SystemAppearanceServicing)? = nil,
        appearanceExplanationStore: (any AppearanceAutomationExplanationStoring)? = nil,
        appearanceAnnouncer: (any AppearanceChangeAnnouncing)? = nil,
        selectedWallpaperURL: URL? = nil
    ) {
        self.wallpaperApplier = wallpaperApplier
        self.resourceAccess = resourceAccess
        self.wallpaperLibrary = wallpaperLibrary
        self.thumbnailService = thumbnailService
        self.systemAppearance = systemAppearance
        self.appearanceExplanationStore = appearanceExplanationStore
        self.appearanceAnnouncer = appearanceAnnouncer
        self.selectedWallpaperURL = selectedWallpaperURL
    }

    static func live() -> ShimuAppModel {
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
        let wallpaperApplier = SpaceSynchronizedDesktopWallpaperService(
            wallpaper: baseWallpaperApplier,
            bookmarkStore: ActiveWallpaperBookmarkStore(),
            resourceAccess: resourceAccess,
            notificationCenter: NSWorkspace.shared.notificationCenter,
            notificationName: NSWorkspace.activeSpaceDidChangeNotification,
            isSynchronizationEnabled: {
                WallpaperSpaceSynchronizationPreference.isEnabled()
            }
        )
        wallpaperApplier.start()
        let systemAppearance = SystemAppearanceService(runner: LiveAppleScriptRunner())
        let thumbnailService = WallpaperThumbnailService()
        return ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: resourceAccess,
            wallpaperLibrary: wallpaperLibrary,
            thumbnailService: thumbnailService,
            systemAppearance: systemAppearance,
            appearanceExplanationStore: AppearanceAutomationExplanationStore(),
            appearanceAnnouncer: LiveAppearanceChangeAnnouncer()
        )
    }

    func applyWallpaper(at url: URL) async {
        guard !isApplyingWallpaper else {
            pendingWallpaperURL = url
            return
        }

        isApplyingWallpaper = true
        defer {
            isApplyingWallpaper = false
            pendingWallpaperURL = nil
        }

        var nextURL: URL? = url
        while let currentURL = nextURL {
            pendingWallpaperURL = nil
            await applySingleWallpaper(at: currentURL)
            nextURL = pendingWallpaperURL
        }
    }

    private func applySingleWallpaper(at url: URL) async {
        presentedError = nil
        await Task.yield()
        let startedAccess = resourceAccess.startAccessing(url)
        guard startedAccess || FileManager.default.isReadableFile(atPath: url.path) else {
            presentedError = .fileAccessDenied
            return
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
        default:
            presentedError = WallpaperPresentationError(result: result)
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
    }

    func refreshWallpaperLibrary() async {
        guard canRefreshWallpaperLibrary, let wallpaperLibrary else { return }
        let requestID = beginWallpaperLibraryRequest()
        let state = await wallpaperLibrary.restoreFolder()
        finishWallpaperLibraryRequest(state, requestID: requestID)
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

    func bindWallpaper(_ item: WallpaperItem, to mode: SystemAppearanceMode) {
        guard !isGlobalSystemWriteInProgress,
              case .loaded(_, let items) = wallpaperLibraryState,
              items.contains(where: { $0.id == item.id }) else { return }

        updateAppearanceBinding(item.displayName, for: mode)
    }

    func clearAppearanceBinding(for mode: SystemAppearanceMode) {
        guard !isGlobalSystemWriteInProgress else { return }
        switch wallpaperLibraryState {
        case .loaded, .empty:
            updateAppearanceBinding(nil, for: mode)
        default:
            return
        }
    }

    func boundModes(for item: WallpaperItem) -> Set<SystemAppearanceMode> {
        appearanceBindings.modes(boundTo: item.displayName)
    }

    private func updateAppearanceBinding(_ fileName: String?, for mode: SystemAppearanceMode) {
        guard appearanceBindings.fileName(for: mode) != fileName else { return }
        appearanceBindings.setFileName(fileName, for: mode)
        wallpaperLibrary?.persistAppearanceBinding(appearanceBindings)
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
            try systemAppearance.setMode(mode)
            systemAppearanceMode = mode
            failedAppearanceMode = nil
            appearanceAnnouncer?.announce(mode)
        } catch {
            appearanceError = mappedAppearanceError(error)
            failedAppearanceMode = mode
        }
    }

    private func mappedAppearanceError(_ error: any Error) -> SystemAppearanceError {
        error as? SystemAppearanceError ?? .executionFailed
    }

    #if DEBUG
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
            appearanceAnnouncer: AppearanceChangeAnnouncingSpyingStub()
        )

        model.hasRestoredWallpaperLibrary = true
        model.systemAppearanceMode = .light

        switch scenario {
        case "onboarding":
            model.wallpaperLibraryState = .noFolder
        case "appearanceExplanation":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
        case "appearanceBinding":
            library.appearanceBindingToReturn = .fixture(lightFileName: item.displayName)
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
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
