import Foundation

@MainActor
protocol WallpaperAppearanceBindingStoring: AnyObject {
    func loadBinding(for folderURL: URL) -> WallpaperAppearanceBinding
    func saveBinding(_ binding: WallpaperAppearanceBinding, for folderURL: URL)
}
