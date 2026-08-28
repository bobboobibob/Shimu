import Foundation

nonisolated protocol WallpaperFileEnumerating: Sendable {
    func items(in folderURL: URL) async throws -> [WallpaperItem]
}

