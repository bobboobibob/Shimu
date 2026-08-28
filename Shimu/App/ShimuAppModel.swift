import Foundation
import Observation

@Observable
@MainActor
final class ShimuAppModel {
    private(set) var selectedWallpaperURL: URL?
    private(set) var isApplyingWallpaper = false
    private(set) var wallpaperLibraryState: WallpaperLibraryState = .noFolder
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
        let resourceAccess = LiveSecurityScopedResourceAccess()
        let wallpaperLibrary = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStore(),
            bookmarkClient: LiveWallpaperFolderBookmarkClient(),
            resourceAccess: resourceAccess,
            enumerator: LiveWallpaperFileEnumerator()
        )
        return ShimuAppModel(
            wallpaperApplier: DesktopWallpaperService(client: LiveDesktopWallpaperClient()),
            resourceAccess: resourceAccess,
            wallpaperLibrary: wallpaperLibrary,
            systemAppearance: SystemAppearanceService(runner: LiveAppleScriptRunner()),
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
        guard resourceAccess.startAccessing(url) else {
            presentedError = .fileAccessDenied
            return
        }
        defer { resourceAccess.stopAccessing(url) }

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
    }

    func refreshSystemAppearance() async {
        guard appearanceExplanationStore?.hasExplained == true,
              let systemAppearance
        else {
            return
        }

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
}
