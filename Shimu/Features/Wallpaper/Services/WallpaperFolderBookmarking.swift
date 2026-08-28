import Foundation

@MainActor
protocol WallpaperFolderBookmarking: AnyObject {
    func createBookmark(for url: URL) throws -> Data
    func resolveBookmark(_ data: Data) throws -> ResolvedWallpaperFolderBookmark
}

