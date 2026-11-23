nonisolated enum WallpaperAllSpacesResult: Equatable, Sendable {
    /// Every Space now records the wallpaper and WallpaperAgent reloaded it.
    case applied(updatedEntries: Int)
    /// Every Space already recorded the wallpaper; nothing was written.
    case alreadyApplied
    /// The wallpaper store could not be read, backed up or written.
    case storeUnavailable
    /// The store no longer has the layout this build understands (likely a macOS update).
    case unrecognizedFormat
    /// WallpaperAgent never recorded the wallpaper that was just applied.
    case wallpaperNotRecorded
    /// WallpaperAgent could not be restarted after writing the store.
    case restartFailed
    /// WallpaperAgent kept overwriting the store with its previous state.
    case notPersisted
}
