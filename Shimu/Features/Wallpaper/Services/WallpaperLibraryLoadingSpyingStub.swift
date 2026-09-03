import Foundation

#if DEBUG
@MainActor
final class WallpaperLibraryLoadingSpyingStub: WallpaperLibraryLoading {
    var restoreResultToReturn: WallpaperLibraryState = .noFolder
    var selectResultToReturn: WallpaperLibraryState = .noFolder
    var restoreHandler: (@MainActor () async -> WallpaperLibraryState)?
    var selectHandler: (@MainActor (URL) async -> WallpaperLibraryState)?
    private(set) var restoreCallCount = 0
    private(set) var selectedURLs: [URL] = []
    private(set) var persistedOrders: [[WallpaperItem]] = []

    func restoreFolder() async -> WallpaperLibraryState {
        restoreCallCount += 1
        if let restoreHandler {
            return await restoreHandler()
        }
        return restoreResultToReturn
    }

    func selectFolder(at url: URL) async -> WallpaperLibraryState {
        selectedURLs.append(url)
        if let selectHandler {
            return await selectHandler(url)
        }
        return selectResultToReturn
    }

    func persistOrder(_ items: [WallpaperItem]) {
        persistedOrders.append(items)
    }
}
#endif
