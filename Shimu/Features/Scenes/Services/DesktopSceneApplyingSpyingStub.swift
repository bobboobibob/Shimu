import Foundation

#if DEBUG
@MainActor
final class DesktopSceneApplyingSpyingStub: DesktopSceneApplying {
    var outcomeToReturn = DesktopSceneApplyOutcome(
        result: .success,
        resolvedWallpaperURL: URL(fileURLWithPath: "/tmp/scene.jpg"),
        refreshedBookmark: nil
    )
    var applyHandler: (@MainActor (DesktopScene) async -> DesktopSceneApplyOutcome)?
    private(set) var appliedScenes: [DesktopScene] = []

    func apply(_ scene: DesktopScene) async -> DesktopSceneApplyOutcome {
        appliedScenes.append(scene)
        if let applyHandler {
            return await applyHandler(scene)
        }
        return outcomeToReturn
    }
}
#endif
