import Foundation

@MainActor
protocol DesktopWallpaperApplying: AnyObject {
    func applyWallpaper(at imageURL: URL) async -> DesktopWallpaperApplyResult
}
