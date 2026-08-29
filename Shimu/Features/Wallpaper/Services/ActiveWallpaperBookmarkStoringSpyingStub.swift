import Foundation

#if DEBUG
@MainActor
final class ActiveWallpaperBookmarkStoringSpyingStub: ActiveWallpaperBookmarkStoring {
    var bookmarkToCreate = Data([1])
    var createErrorToThrow: (any Error)?
    var createHandler: (@MainActor (URL) throws -> Data)?
    var bookmarkToLoad: Data?
    var resolvedBookmarkToReturn = ResolvedActiveWallpaperBookmark(
        url: URL(fileURLWithPath: "/tmp/wallpaper.jpg"),
        isStale: false
    )
    var resolveErrorToThrow: (any Error)?
    var resolveHandler: (@MainActor (Data) throws -> ResolvedActiveWallpaperBookmark)?
    private(set) var createdURLs: [URL] = []
    private(set) var savedBookmarks: [Data] = []
    private(set) var loadCallCount = 0
    private(set) var resolvedBookmarks: [Data] = []
    private(set) var removeCallCount = 0

    func createBookmark(for url: URL) throws -> Data {
        createdURLs.append(url)
        if let createHandler {
            return try createHandler(url)
        }
        if let createErrorToThrow {
            throw createErrorToThrow
        }
        return bookmarkToCreate
    }

    func save(_ data: Data) {
        savedBookmarks.append(data)
        bookmarkToLoad = data
    }

    func load() -> Data? {
        loadCallCount += 1
        return bookmarkToLoad
    }

    func resolveBookmark(_ data: Data) throws -> ResolvedActiveWallpaperBookmark {
        resolvedBookmarks.append(data)
        if let resolveHandler {
            return try resolveHandler(data)
        }
        if let resolveErrorToThrow {
            throw resolveErrorToThrow
        }
        return resolvedBookmarkToReturn
    }

    func remove() {
        removeCallCount += 1
        bookmarkToLoad = nil
    }
}
#endif
