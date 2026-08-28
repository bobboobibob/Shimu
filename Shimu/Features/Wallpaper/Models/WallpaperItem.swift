import Foundation

nonisolated struct WallpaperItem: Identifiable, Equatable, Sendable {
    let id: URL
    let url: URL
    let displayName: String
    let fileExtension: String
    let modificationDate: Date

    init(url: URL, modificationDate: Date) {
        let standardizedURL = url.standardizedFileURL
        self.id = standardizedURL
        self.url = standardizedURL
        self.displayName = standardizedURL.lastPathComponent
        self.fileExtension = standardizedURL.pathExtension.lowercased()
        self.modificationDate = modificationDate
    }

    var thumbnailCacheKey: String {
        "\(url.path)|\(modificationDate.timeIntervalSinceReferenceDate)"
    }
}

#if DEBUG
extension WallpaperItem {
    static func fixture(
        url: URL,
        modificationDate: Date = Date(timeIntervalSinceReferenceDate: 1)
    ) -> WallpaperItem {
        WallpaperItem(url: url, modificationDate: modificationDate)
    }
}
#endif

