import Foundation

#if DEBUG
@MainActor
final class WallpaperFolderBookmarkingSpyingStub: WallpaperFolderBookmarking {
    var createdDataToReturn = Data([1])
    var resolvedBookmarkToReturn = ResolvedWallpaperFolderBookmark(
        url: URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true),
        isStale: false
    )
    var createErrorToThrow: (any Error)?
    var resolveErrorToThrow: (any Error)?

    private(set) var createdURLs: [URL] = []
    private(set) var resolvedData: [Data] = []

    func createBookmark(for url: URL) throws -> Data {
        createdURLs.append(url)
        if let createErrorToThrow {
            throw createErrorToThrow
        }
        return createdDataToReturn
    }

    func resolveBookmark(_ data: Data) throws -> ResolvedWallpaperFolderBookmark {
        resolvedData.append(data)
        if let resolveErrorToThrow {
            throw resolveErrorToThrow
        }
        return resolvedBookmarkToReturn
    }
}
#endif

