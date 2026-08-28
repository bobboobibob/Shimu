import Foundation

@MainActor
final class DesktopSceneApplier: DesktopSceneApplying {
    private let bookmarkClient: any DesktopSceneBookmarking
    private let resourceAccess: any SecurityScopedResourceAccessing
    private let validator: any DesktopSceneWallpaperValidating
    private let appearance: any SystemAppearanceServicing
    private let wallpaper: any DesktopWallpaperApplying

    init(
        bookmarkClient: any DesktopSceneBookmarking,
        resourceAccess: any SecurityScopedResourceAccessing,
        validator: any DesktopSceneWallpaperValidating,
        appearance: any SystemAppearanceServicing,
        wallpaper: any DesktopWallpaperApplying
    ) {
        self.bookmarkClient = bookmarkClient
        self.resourceAccess = resourceAccess
        self.validator = validator
        self.appearance = appearance
        self.wallpaper = wallpaper
    }

    func apply(_ scene: DesktopScene) async -> DesktopSceneApplyOutcome {
        let resolved: ResolvedDesktopSceneBookmark
        do {
            resolved = try bookmarkClient.resolveBookmark(scene.wallpaperBookmark)
        } catch {
            return failure(stage: .wallpaperFile)
        }

        guard resourceAccess.startAccessing(resolved.url) else {
            return failure(stage: .wallpaperFile)
        }
        defer { resourceAccess.stopAccessing(resolved.url) }

        guard validator.isValidWallpaper(at: resolved.url) else {
            return failure(stage: .wallpaperFile)
        }

        let refreshedBookmark: Data?
        if resolved.isStale {
            do {
                refreshedBookmark = try bookmarkClient.createBookmark(for: resolved.url)
            } catch {
                return failure(stage: .wallpaperFile)
            }
        } else {
            refreshedBookmark = nil
        }

        let originalAppearance: SystemAppearanceMode
        do {
            originalAppearance = try appearance.currentMode()
        } catch {
            return failure(
                stage: .appearancePreflight,
                resolvedURL: resolved.url,
                refreshedBookmark: refreshedBookmark
            )
        }

        let appearanceChanged = originalAppearance != scene.appearance
        if appearanceChanged {
            do {
                try appearance.setMode(scene.appearance)
            } catch {
                return failure(
                    stage: .appearanceChange,
                    resolvedURL: resolved.url,
                    refreshedBookmark: refreshedBookmark
                )
            }
        }

        let wallpaperResult = await wallpaper.applyWallpaper(at: resolved.url)
        guard wallpaperResult != .success else {
            return DesktopSceneApplyOutcome(
                result: .success,
                resolvedWallpaperURL: resolved.url,
                refreshedBookmark: refreshedBookmark
            )
        }

        var rollbackFailures: [DesktopSceneRollbackComponent] = []
        if case .rollbackPartiallyFailed = wallpaperResult {
            rollbackFailures.append(.wallpaper)
        }
        if appearanceChanged {
            do {
                try appearance.setMode(originalAppearance)
            } catch {
                rollbackFailures.append(.appearance)
            }
        }

        let result: DesktopSceneApplyResult = rollbackFailures.isEmpty
            ? .failedAndRestored(stage: .wallpaperChange)
            : .failedAndRollbackIncomplete(
                stage: .wallpaperChange,
                rollbackFailures: rollbackFailures
            )
        return DesktopSceneApplyOutcome(
            result: result,
            resolvedWallpaperURL: resolved.url,
            refreshedBookmark: refreshedBookmark
        )
    }

    private func failure(
        stage: DesktopSceneApplyStage,
        resolvedURL: URL? = nil,
        refreshedBookmark: Data? = nil
    ) -> DesktopSceneApplyOutcome {
        DesktopSceneApplyOutcome(
            result: .failedAndRestored(stage: stage),
            resolvedWallpaperURL: resolvedURL,
            refreshedBookmark: refreshedBookmark
        )
    }
}

