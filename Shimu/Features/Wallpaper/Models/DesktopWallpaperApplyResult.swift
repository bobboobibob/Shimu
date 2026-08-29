enum DesktopWallpaperApplyResult: Equatable {
    case success
    case synchronizationPreparationFailed
    case noScreens
    case snapshotFailed(screenID: UInt32)
    case applyFailed(screenID: UInt32)
    case rollbackPartiallyFailed(applyScreenID: UInt32, rollbackScreenIDs: [UInt32])
}
