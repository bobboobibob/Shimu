import Foundation

@MainActor
final class WallpaperFolderBookmarkStore: WallpaperFolderBookmarkStoring {
    private let defaults: UserDefaults
    private let key = "wallpaperFolderBookmark.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> Data? {
        defaults.data(forKey: key)
    }

    func save(_ data: Data) {
        defaults.set(data, forKey: key)
    }

    func remove() {
        defaults.removeObject(forKey: key)
    }
}

