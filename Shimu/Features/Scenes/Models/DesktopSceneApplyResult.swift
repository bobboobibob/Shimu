nonisolated enum DesktopSceneApplyResult: Equatable, Sendable {
    case success
    case failedAndRestored(stage: DesktopSceneApplyStage)
    case failedAndRollbackIncomplete(
        stage: DesktopSceneApplyStage,
        rollbackFailures: [DesktopSceneRollbackComponent]
    )
}

