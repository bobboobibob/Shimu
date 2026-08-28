import Foundation

@MainActor
final class LiveDesktopSceneWallpaperValidator: DesktopSceneWallpaperValidating {
    private let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "heic"]

    func isValidWallpaper(at url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
            && FileManager.default.isReadableFile(atPath: url.path)
    }
}

