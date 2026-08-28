import Foundation

@MainActor
final class DesktopScenePreviewService: DesktopScenePreviewLoading {
    private let bookmarkClient: any DesktopSceneBookmarking
    private let resourceAccess: any SecurityScopedResourceAccessing
    private let validator: any DesktopSceneWallpaperValidating
    private let thumbnailService: WallpaperThumbnailService

    init(
        bookmarkClient: any DesktopSceneBookmarking,
        resourceAccess: any SecurityScopedResourceAccessing,
        validator: any DesktopSceneWallpaperValidating,
        thumbnailService: WallpaperThumbnailService
    ) {
        self.bookmarkClient = bookmarkClient
        self.resourceAccess = resourceAccess
        self.validator = validator
        self.thumbnailService = thumbnailService
    }

    func preview(for scene: DesktopScene) async -> DesktopScenePreviewResult {
        let resolved: ResolvedDesktopSceneBookmark
        do {
            resolved = try bookmarkClient.resolveBookmark(scene.wallpaperBookmark)
        } catch {
            return .unavailable
        }

        guard resourceAccess.startAccessing(resolved.url) else { return .unavailable }
        defer { resourceAccess.stopAccessing(resolved.url) }
        guard validator.isValidWallpaper(at: resolved.url) else { return .unavailable }

        let values = try? resolved.url.resourceValues(forKeys: [.contentModificationDateKey])
        let item = WallpaperItem(
            url: resolved.url,
            modificationDate: values?.contentModificationDate ?? .distantPast
        )
        guard let image = await thumbnailService.thumbnail(for: item, maxPixelSize: 400) else {
            return .unavailable
        }

        let refreshedBookmark: Data?
        if resolved.isStale {
            refreshedBookmark = try? bookmarkClient.createBookmark(for: resolved.url)
        } else {
            refreshedBookmark = nil
        }
        return .available(image: image, refreshedBookmark: refreshedBookmark)
    }
}

