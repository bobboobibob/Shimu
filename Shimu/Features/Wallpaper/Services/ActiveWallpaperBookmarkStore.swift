import Foundation

@MainActor
final class ActiveWallpaperBookmarkStore: ActiveWallpaperBookmarkStoring {
    private let defaults: UserDefaults
    private let key = "activeWallpaperBookmark.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func createBookmark(for url: URL) throws -> Data {
        try url.bookmarkData(
            options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    func save(_ data: Data) {
        defaults.set(data, forKey: key)
    }

    func load() -> Data? {
        defaults.data(forKey: key)
    }

    func resolveBookmark(_ data: Data) throws -> ResolvedActiveWallpaperBookmark {
        var isStale = false
        let url = try URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        return ResolvedActiveWallpaperBookmark(url: url, isStale: isStale)
    }

    func remove() {
        defaults.removeObject(forKey: key)
    }
}
