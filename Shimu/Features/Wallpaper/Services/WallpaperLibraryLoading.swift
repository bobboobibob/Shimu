import Foundation

@MainActor
protocol WallpaperLibraryLoading: AnyObject {
    func restoreFolder() async -> WallpaperLibraryState
    func selectFolder(at url: URL) async -> WallpaperLibraryState
    func persistOrder(_ items: [WallpaperItem])
    func loadAppearanceBinding() -> WallpaperAppearanceBinding
    func persistAppearanceBinding(_ binding: WallpaperAppearanceBinding)
}
