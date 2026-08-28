import Foundation

#if DEBUG
actor WallpaperFileEnumeratingSpyingStub: WallpaperFileEnumerating {
    private var itemsToReturn: [WallpaperItem] = []
    private var handler: (@Sendable (URL) async throws -> [WallpaperItem])?
    private(set) var requestedFolderURLs: [URL] = []
    private(set) var cancellationCount = 0

    func setItemsToReturn(_ items: [WallpaperItem]) {
        itemsToReturn = items
        handler = nil
    }

    func setHandler(
        _ handler: @escaping @Sendable (URL) async throws -> [WallpaperItem]
    ) {
        self.handler = handler
    }

    func items(in folderURL: URL) async throws -> [WallpaperItem] {
        requestedFolderURLs.append(folderURL)
        do {
            if let handler {
                return try await handler(folderURL)
            }
            try Task.checkCancellation()
            return itemsToReturn
        } catch is CancellationError {
            cancellationCount += 1
            throw CancellationError()
        }
    }
}
#endif

