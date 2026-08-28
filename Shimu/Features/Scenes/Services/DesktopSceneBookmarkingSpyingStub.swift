import Foundation

#if DEBUG
@MainActor
final class DesktopSceneBookmarkingSpyingStub: DesktopSceneBookmarking {
    var createdDataToReturn = Data([4, 5, 6])
    var resolvedBookmarkToReturn = ResolvedDesktopSceneBookmark(
        url: URL(fileURLWithPath: "/tmp/scene.jpg"),
        isStale: false
    )
    var createErrorToThrow: (any Error)?
    var resolveErrorToThrow: (any Error)?
    private(set) var createdURLs: [URL] = []
    private(set) var resolvedData: [Data] = []

    func createBookmark(for url: URL) throws -> Data {
        createdURLs.append(url)
        if let createErrorToThrow { throw createErrorToThrow }
        return createdDataToReturn
    }

    func resolveBookmark(_ data: Data) throws -> ResolvedDesktopSceneBookmark {
        resolvedData.append(data)
        if let resolveErrorToThrow { throw resolveErrorToThrow }
        return resolvedBookmarkToReturn
    }
}
#endif

