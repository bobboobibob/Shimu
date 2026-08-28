import Foundation
import Observation

@Observable
@MainActor
final class ShimuAppModel {
    private(set) var selectedWallpaperURL: URL?
    private(set) var isApplyingWallpaper = false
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

    init(
        wallpaperApplier: any DesktopWallpaperApplying,
        resourceAccess: any SecurityScopedResourceAccessing,
        selectedWallpaperURL: URL? = nil
    ) {
        self.wallpaperApplier = wallpaperApplier
        self.resourceAccess = resourceAccess
        self.selectedWallpaperURL = selectedWallpaperURL
    }

    static func live() -> ShimuAppModel {
        ShimuAppModel(
            wallpaperApplier: DesktopWallpaperService(client: LiveDesktopWallpaperClient()),
            resourceAccess: LiveSecurityScopedResourceAccess()
        )
    }

    func applyWallpaper(at url: URL) async {
        guard !isApplyingWallpaper else { return }

        isApplyingWallpaper = true
        presentedError = nil
        defer { isApplyingWallpaper = false }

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
}
