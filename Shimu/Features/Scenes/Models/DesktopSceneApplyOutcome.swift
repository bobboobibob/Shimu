import Foundation

nonisolated struct DesktopSceneApplyOutcome: Equatable, Sendable {
    let result: DesktopSceneApplyResult
    let resolvedWallpaperURL: URL?
    let refreshedBookmark: Data?
}

