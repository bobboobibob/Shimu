import Foundation

@MainActor
protocol WallpaperFolderBookmarkStoring: AnyObject {
    func load() -> Data?
    func save(_ data: Data)
    func remove()
}

