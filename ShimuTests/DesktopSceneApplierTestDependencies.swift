import Foundation
@testable import Shimu

@MainActor
struct DesktopSceneApplierTestDependencies {
    let applier: DesktopSceneApplier
    let resolvedURL: URL
    let bookmarkClient: DesktopSceneBookmarkingSpyingStub
    let resourceAccess: SecurityScopedResourceAccessingSpyingStub
    let validator: DesktopSceneWallpaperValidatingSpyingStub
    let appearance: SystemAppearanceServicingSpyingStub
    let wallpaper: DesktopWallpaperApplyingSpyingStub
}
