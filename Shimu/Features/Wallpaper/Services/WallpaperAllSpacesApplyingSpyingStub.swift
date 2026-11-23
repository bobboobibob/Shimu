#if DEBUG
import Foundation

@MainActor
final class WallpaperAllSpacesApplyingSpyingStub: WallpaperAllSpacesApplying {
    var resultToReturn: WallpaperAllSpacesResult = .applied(updatedEntries: 1)
    var applyHandler: (@MainActor (URL) async -> WallpaperAllSpacesResult)?
    private(set) var appliedURLs: [URL] = []

    func applyToAllSpaces(imageURL: URL) async -> WallpaperAllSpacesResult {
        appliedURLs.append(imageURL)
        if let applyHandler {
            return await applyHandler(imageURL)
        }
        return resultToReturn
    }
}
#endif
