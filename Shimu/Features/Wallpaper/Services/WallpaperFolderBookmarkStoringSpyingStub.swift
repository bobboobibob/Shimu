import Foundation

#if DEBUG
@MainActor
final class WallpaperFolderBookmarkStoringSpyingStub: WallpaperFolderBookmarkStoring {
    var dataToLoad: Data?
    private(set) var savedData: [Data] = []
    private(set) var removeCallCount = 0

    func load() -> Data? {
        dataToLoad
    }

    func save(_ data: Data) {
        savedData.append(data)
        dataToLoad = data
    }

    func remove() {
        removeCallCount += 1
        dataToLoad = nil
    }
}
#endif

