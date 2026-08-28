import CoreGraphics

#if DEBUG
@MainActor
final class DesktopScenePreviewLoadingSpyingStub: DesktopScenePreviewLoading {
    var resultToReturn: DesktopScenePreviewResult = .unavailable
    private(set) var previewedScenes: [DesktopScene] = []

    func preview(for scene: DesktopScene) async -> DesktopScenePreviewResult {
        previewedScenes.append(scene)
        return resultToReturn
    }
}
#endif
