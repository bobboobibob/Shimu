import Foundation

#if DEBUG
@MainActor
final class DesktopSceneWallpaperValidatingSpyingStub: DesktopSceneWallpaperValidating {
    var isValidToReturn = true
    private(set) var validatedURLs: [URL] = []

    func isValidWallpaper(at url: URL) -> Bool {
        validatedURLs.append(url)
        return isValidToReturn
    }
}
#endif

