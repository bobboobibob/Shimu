import Foundation
import Observation

@Observable
@MainActor
final class ShimuAppModel {
    private(set) var selectedWallpaperURL: URL?
    private(set) var isApplyingWallpaper = false
    private(set) var wallpaperLibraryState: WallpaperLibraryState = .noFolder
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
    @ObservationIgnored private var hasRestoredWallpaperLibrary = false
    @ObservationIgnored private var wallpaperLibraryRequestID = 0
    @ObservationIgnored private var pendingWallpaperURL: URL?

    init(
        wallpaperApplier: any DesktopWallpaperApplying,
        resourceAccess: any SecurityScopedResourceAccessing,
        wallpaperLibrary: (any WallpaperLibraryLoading)? = nil,
        thumbnailService: WallpaperThumbnailService = WallpaperThumbnailService(),
        selectedWallpaperURL: URL? = nil
    ) {
        self.wallpaperApplier = wallpaperApplier
        self.resourceAccess = resourceAccess
        self.wallpaperLibrary = wallpaperLibrary
        self.thumbnailService = thumbnailService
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
            wallpaperLibrary: wallpaperLibrary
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
}
