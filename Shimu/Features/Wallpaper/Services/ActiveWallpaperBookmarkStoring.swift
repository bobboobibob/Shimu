import Foundation

@MainActor
protocol ActiveWallpaperBookmarkStoring: AnyObject {
    func createBookmark(for url: URL) throws -> Data
    func save(_ data: Data)
    func load() -> Data?
    func resolveBookmark(_ data: Data) throws -> ResolvedActiveWallpaperBookmark
    func remove()
}
