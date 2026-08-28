@MainActor
protocol DesktopScenePreviewLoading: AnyObject {
    func preview(for scene: DesktopScene) async -> DesktopScenePreviewResult
}

