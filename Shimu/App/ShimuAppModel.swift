import AppKit
import CoreGraphics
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
    private(set) var desktopScenes: [DesktopScene] = []
    private(set) var unavailableSceneIDs: Set<DesktopScene.ID> = []
    private(set) var isApplyingScene = false
    private(set) var desktopSceneStatus: DesktopSceneStatus?
    private(set) var desktopSceneStoreError: DesktopSceneStoreError?
    var desktopSceneDraft: DesktopSceneDraft?
    var scenePendingDeletion: DesktopScene?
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
    var isPresentingSceneDeletion: Bool {
        get { scenePendingDeletion != nil }
        set {
            if !newValue {
                scenePendingDeletion = nil
            }
        }
    }
    var isGlobalSystemWriteInProgress: Bool {
        isApplyingWallpaper || isChangingAppearance || isApplyingScene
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
    @ObservationIgnored private let desktopSceneStore: (any DesktopSceneStoring)?
    @ObservationIgnored private let desktopSceneBookmarker: (any DesktopSceneBookmarking)?
    @ObservationIgnored private let desktopSceneApplier: (any DesktopSceneApplying)?
    @ObservationIgnored private let desktopScenePreviewLoader: (any DesktopScenePreviewLoading)?
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private var hasRestoredWallpaperLibrary = false
    @ObservationIgnored private var wallpaperLibraryRequestID = 0
    @ObservationIgnored private var pendingWallpaperURL: URL?
    @ObservationIgnored private var hasLoadedDesktopScenes = false

    init(
        wallpaperApplier: any DesktopWallpaperApplying,
        resourceAccess: any SecurityScopedResourceAccessing,
        wallpaperLibrary: (any WallpaperLibraryLoading)? = nil,
        thumbnailService: WallpaperThumbnailService = WallpaperThumbnailService(),
        systemAppearance: (any SystemAppearanceServicing)? = nil,
        appearanceExplanationStore: (any AppearanceAutomationExplanationStoring)? = nil,
        appearanceAnnouncer: (any AppearanceChangeAnnouncing)? = nil,
        desktopSceneStore: (any DesktopSceneStoring)? = nil,
        desktopSceneBookmarker: (any DesktopSceneBookmarking)? = nil,
        desktopSceneApplier: (any DesktopSceneApplying)? = nil,
        desktopScenePreviewLoader: (any DesktopScenePreviewLoading)? = nil,
        now: @escaping @MainActor () -> Date = { .now },
        selectedWallpaperURL: URL? = nil
    ) {
        self.wallpaperApplier = wallpaperApplier
        self.resourceAccess = resourceAccess
        self.wallpaperLibrary = wallpaperLibrary
        self.thumbnailService = thumbnailService
        self.systemAppearance = systemAppearance
        self.appearanceExplanationStore = appearanceExplanationStore
        self.appearanceAnnouncer = appearanceAnnouncer
        self.desktopSceneStore = desktopSceneStore
        self.desktopSceneBookmarker = desktopSceneBookmarker
        self.desktopSceneApplier = desktopSceneApplier
        self.desktopScenePreviewLoader = desktopScenePreviewLoader
        self.now = now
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
            orderStore: wallpaperOrderStore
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
        let sceneBookmarker = LiveDesktopSceneBookmarkClient()
        let sceneValidator = LiveDesktopSceneWallpaperValidator()
        return ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: resourceAccess,
            wallpaperLibrary: wallpaperLibrary,
            thumbnailService: thumbnailService,
            systemAppearance: systemAppearance,
            appearanceExplanationStore: AppearanceAutomationExplanationStore(),
            appearanceAnnouncer: LiveAppearanceChangeAnnouncer(),
            desktopSceneStore: DesktopSceneStore(),
            desktopSceneBookmarker: sceneBookmarker,
            desktopSceneApplier: DesktopSceneApplier(
                bookmarkClient: sceneBookmarker,
                resourceAccess: resourceAccess,
                validator: sceneValidator,
                appearance: systemAppearance,
                wallpaper: wallpaperApplier
            ),
            desktopScenePreviewLoader: DesktopScenePreviewService(
                bookmarkClient: sceneBookmarker,
                resourceAccess: resourceAccess,
                validator: sceneValidator,
                thumbnailService: thumbnailService
            )
        )
    }

    func applyWallpaper(at url: URL) async {
        guard !isApplyingScene else { return }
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
        guard !isApplyingScene else { return }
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

    func loadDesktopScenesIfNeeded() async {
        guard !hasLoadedDesktopScenes, let desktopSceneStore else { return }
        hasLoadedDesktopScenes = true
        do {
            desktopScenes = DesktopScene.sortedForDisplay(try await desktopSceneStore.load())
            desktopSceneStoreError = nil
        } catch {
            desktopSceneStoreError = mappedSceneStoreError(error)
        }
    }

    func beginCreatingDesktopScene(from item: WallpaperItem) {
        guard !isGlobalSystemWriteInProgress else { return }
        desktopSceneDraft = .create(
            from: item,
            appearance: systemAppearanceMode ?? .light,
            now: now()
        )
    }

    func beginEditingDesktopScene(_ scene: DesktopScene) {
        guard !isGlobalSystemWriteInProgress else { return }
        desktopSceneDraft = .edit(scene)
    }

    func saveDesktopSceneDraft(_ draft: DesktopSceneDraft) async -> Bool {
        guard draft.isValid,
              !isGlobalSystemWriteInProgress,
              let desktopSceneStore,
              let desktopSceneBookmarker
        else {
            return false
        }

        let timestamp = now()
        let scene: DesktopScene
        if let originalScene = draft.originalScene {
            scene = DesktopScene(
                id: originalScene.id,
                name: draft.normalizedName,
                wallpaperBookmark: originalScene.wallpaperBookmark,
                wallpaperDisplayName: originalScene.wallpaperDisplayName,
                appearance: draft.appearance,
                createdAt: originalScene.createdAt,
                updatedAt: timestamp,
                lastUsedAt: originalScene.lastUsedAt
            )
        } else {
            guard let wallpaperURL = draft.wallpaperURL else { return false }
            let bookmark: Data
            do {
                bookmark = try desktopSceneBookmarker.createBookmark(for: wallpaperURL)
            } catch {
                desktopSceneStoreError = .writeFailed
                return false
            }
            scene = DesktopScene(
                id: draft.id,
                name: draft.normalizedName,
                wallpaperBookmark: bookmark,
                wallpaperDisplayName: draft.wallpaperDisplayName,
                appearance: draft.appearance,
                createdAt: draft.createdAt,
                updatedAt: timestamp,
                lastUsedAt: nil
            )
        }

        var candidateScenes = desktopScenes.filter { $0.id != scene.id }
        candidateScenes.append(scene)
        candidateScenes = DesktopScene.sortedForDisplay(candidateScenes)
        do {
            try await desktopSceneStore.save(candidateScenes)
            desktopScenes = candidateScenes
            desktopSceneStoreError = nil
            desktopSceneDraft = nil
            return true
        } catch {
            desktopSceneStoreError = mappedSceneStoreError(error)
            return false
        }
    }

    func requestDesktopSceneDeletion(_ scene: DesktopScene) {
        guard !isGlobalSystemWriteInProgress else { return }
        scenePendingDeletion = scene
    }

    func deleteDesktopScene(_ scene: DesktopScene) async {
        guard !isGlobalSystemWriteInProgress, let desktopSceneStore else { return }
        let candidateScenes = desktopScenes.filter { $0.id != scene.id }
        do {
            try await desktopSceneStore.save(candidateScenes)
            desktopScenes = DesktopScene.sortedForDisplay(candidateScenes)
            unavailableSceneIDs.remove(scene.id)
            scenePendingDeletion = nil
            desktopSceneStoreError = nil
        } catch {
            desktopSceneStoreError = mappedSceneStoreError(error)
        }
    }

    func applyDesktopScene(_ scene: DesktopScene) async {
        guard !isGlobalSystemWriteInProgress, let desktopSceneApplier else { return }
        isApplyingScene = true
        desktopSceneStatus = nil
        defer { isApplyingScene = false }

        let outcome = await desktopSceneApplier.apply(scene)
        switch outcome.result {
        case .success:
            await recordSuccessfulSceneApplication(scene, outcome: outcome)
        case .failedAndRestored:
            desktopSceneStatus = .failedAndRestored
        case .failedAndRollbackIncomplete:
            desktopSceneStatus = .failedAndRollbackIncomplete
        }
    }

    func desktopScenePreview(for scene: DesktopScene) async -> CGImage? {
        guard let desktopScenePreviewLoader else { return nil }
        switch await desktopScenePreviewLoader.preview(for: scene) {
        case .unavailable:
            unavailableSceneIDs.insert(scene.id)
            return nil
        case .available(let image, let refreshedBookmark):
            unavailableSceneIDs.remove(scene.id)
            if let refreshedBookmark {
                await updateSceneBookmark(scene, data: refreshedBookmark)
            }
            return image
        }
    }

    private func recordSuccessfulSceneApplication(
        _ scene: DesktopScene,
        outcome: DesktopSceneApplyOutcome
    ) async {
        let timestamp = now()
        let updatedScene = DesktopScene(
            id: scene.id,
            name: scene.name,
            wallpaperBookmark: outcome.refreshedBookmark ?? scene.wallpaperBookmark,
            wallpaperDisplayName: scene.wallpaperDisplayName,
            appearance: scene.appearance,
            createdAt: scene.createdAt,
            updatedAt: timestamp,
            lastUsedAt: timestamp
        )
        var candidateScenes = desktopScenes.filter { $0.id != scene.id }
        candidateScenes.append(updatedScene)
        candidateScenes = DesktopScene.sortedForDisplay(candidateScenes)
        desktopScenes = candidateScenes
        selectedWallpaperURL = outcome.resolvedWallpaperURL
        systemAppearanceMode = scene.appearance
        appearanceAnnouncer?.announce(scene.appearance)
        unavailableSceneIDs.remove(scene.id)

        guard let desktopSceneStore else {
            desktopSceneStatus = .appliedMetadataSaveFailed(name: scene.name)
            desktopSceneStoreError = .writeFailed
            return
        }
        do {
            try await desktopSceneStore.save(candidateScenes)
            desktopSceneStatus = .applied(name: scene.name)
            desktopSceneStoreError = nil
        } catch {
            desktopSceneStatus = .appliedMetadataSaveFailed(name: scene.name)
            desktopSceneStoreError = mappedSceneStoreError(error)
        }
    }

    private func updateSceneBookmark(_ scene: DesktopScene, data: Data) async {
        guard data != scene.wallpaperBookmark, let desktopSceneStore else { return }
        let updatedScene = DesktopScene(
            id: scene.id,
            name: scene.name,
            wallpaperBookmark: data,
            wallpaperDisplayName: scene.wallpaperDisplayName,
            appearance: scene.appearance,
            createdAt: scene.createdAt,
            updatedAt: now(),
            lastUsedAt: scene.lastUsedAt
        )
        var candidateScenes = desktopScenes.filter { $0.id != scene.id }
        candidateScenes.append(updatedScene)
        candidateScenes = DesktopScene.sortedForDisplay(candidateScenes)
        do {
            try await desktopSceneStore.save(candidateScenes)
            desktopScenes = candidateScenes
        } catch {
            desktopSceneStoreError = mappedSceneStoreError(error)
        }
    }

    private func mappedSceneStoreError(_ error: any Error) -> DesktopSceneStoreError {
        error as? DesktopSceneStoreError ?? .writeFailed
    }

    #if DEBUG
    private static func uiTestModel(scenario: String) -> ShimuAppModel {
        let item = WallpaperItem.fixture(
            url: URL(fileURLWithPath: "/tmp/wallpaper-1.jpg")
        )
        let scene = DesktopScene.fixture(name: "工作", wallpaperDisplayName: item.displayName)
        let wallpaperApplier = DesktopWallpaperApplyingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "测试壁纸", items: [item])
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .light
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = scenario != "appearanceExplanation"
        let sceneStore = DesktopSceneStoringSpyingStub(scenes: [scene])
        let sceneApplier = DesktopSceneApplyingSpyingStub()
        let previewLoader = DesktopScenePreviewLoadingSpyingStub()
        if let image = uiTestPreviewImage() {
            previewLoader.resultToReturn = .available(
                image: image,
                refreshedBookmark: nil
            )
        }
        let model = ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: resourceAccess,
            wallpaperLibrary: library,
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            appearanceAnnouncer: AppearanceChangeAnnouncingSpyingStub(),
            desktopSceneStore: sceneStore,
            desktopSceneBookmarker: DesktopSceneBookmarkingSpyingStub(),
            desktopSceneApplier: sceneApplier,
            desktopScenePreviewLoader: previewLoader,
            now: { Date(timeIntervalSinceReferenceDate: 500) }
        )

        model.hasRestoredWallpaperLibrary = true
        model.hasLoadedDesktopScenes = true
        model.systemAppearanceMode = .light

        switch scenario {
        case "onboarding":
            model.wallpaperLibraryState = .noFolder
            model.desktopScenes = []
        case "appearanceExplanation":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
            model.desktopScenes = [scene]
        case "permissionDenied":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
            model.desktopScenes = [scene]
            appearance.currentModeErrorToThrow = .permissionDenied
            model.appearanceError = .permissionDenied
            model.failedAppearanceMode = .dark
        case "sceneUnavailable":
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
            model.desktopScenes = [scene]
            model.unavailableSceneIDs = [scene.id]
            previewLoader.resultToReturn = .unavailable
        default:
            model.wallpaperLibraryState = .loaded(folderName: "测试壁纸", items: [item])
            model.desktopScenes = [scene]
        }
        return model
    }

    private static func uiTestPreviewImage() -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: 4,
            height: 4,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
        context?.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        return context?.makeImage()
    }
    #endif
}
