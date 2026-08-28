@MainActor
protocol DesktopSceneApplying: AnyObject {
    func apply(_ scene: DesktopScene) async -> DesktopSceneApplyOutcome
}

