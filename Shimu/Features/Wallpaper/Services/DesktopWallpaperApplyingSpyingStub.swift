import Foundation

#if DEBUG
@MainActor
final class DesktopWallpaperApplyingSpyingStub: DesktopWallpaperApplying {
    var resultToReturn: DesktopWallpaperApplyResult = .success
    var applyHandler: (@MainActor (URL) async -> DesktopWallpaperApplyResult)?
    private(set) var applyCalls: [URL] = []

    func applyWallpaper(at imageURL: URL) async -> DesktopWallpaperApplyResult {
        applyCalls.append(imageURL)
        if let applyHandler {
            return await applyHandler(imageURL)
        }
        return resultToReturn
    }
}
#endif
