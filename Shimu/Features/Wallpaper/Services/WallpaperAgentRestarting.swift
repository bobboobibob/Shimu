import Foundation

nonisolated protocol WallpaperAgentRestarting: Sendable {
    /// Suspends until another restart will not be throttled by launchd.
    func waitUntilRestartAllowed() async
    /// Kills WallpaperAgent so launchd relaunches it and it reloads the store from disk.
    func restart() async throws
}

nonisolated enum WallpaperAgentRestartError: Error, Equatable {
    case signalFailed(errno: Int32)
    case relaunchTimedOut
}
