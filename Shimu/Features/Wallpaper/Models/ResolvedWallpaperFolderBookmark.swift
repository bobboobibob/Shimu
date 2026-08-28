import Foundation

nonisolated struct ResolvedWallpaperFolderBookmark: Equatable, Sendable {
    let url: URL
    let isStale: Bool
}

