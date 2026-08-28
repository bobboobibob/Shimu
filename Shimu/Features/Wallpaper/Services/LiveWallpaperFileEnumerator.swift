import Foundation

nonisolated struct LiveWallpaperFileEnumerator: WallpaperFileEnumerating {
    private static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "heic"]

    @concurrent
    func items(in folderURL: URL) async throws -> [WallpaperItem] {
        let keys: Set<URLResourceKey> = [
            .contentModificationDateKey,
            .isHiddenKey,
            .isPackageKey,
            .isReadableKey,
            .isRegularFileKey,
            .isSymbolicLinkKey,
        ]
        let urls = try FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants, .skipsSubdirectoryDescendants]
        )

        var items: [WallpaperItem] = []
        items.reserveCapacity(urls.count)

        for url in urls {
            try Task.checkCancellation()
            let values = try url.resourceValues(forKeys: keys)
            let fileExtension = url.pathExtension.lowercased()
            guard Self.supportedExtensions.contains(fileExtension),
                  values.isRegularFile == true,
                  values.isHidden != true,
                  values.isPackage != true,
                  values.isReadable == true,
                  values.isSymbolicLink != true
            else {
                continue
            }

            items.append(
                WallpaperItem(
                    url: url,
                    modificationDate: values.contentModificationDate ?? .distantPast
                )
            )
        }

        return items.sorted { lhs, rhs in
            let nameOrder = lhs.displayName.localizedStandardCompare(rhs.displayName)
            if nameOrder == .orderedSame {
                return lhs.url.path < rhs.url.path
            }
            return nameOrder == .orderedAscending
        }
    }
}

