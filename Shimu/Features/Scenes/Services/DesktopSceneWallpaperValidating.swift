import Foundation

@MainActor
protocol DesktopSceneWallpaperValidating: AnyObject {
    func isValidWallpaper(at url: URL) -> Bool
}

