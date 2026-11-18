#if DEBUG
import Foundation

@MainActor
final class WallpaperAppearanceBindingStoringSpyingStub: WallpaperAppearanceBindingStoring {
    var bindingToReturn: WallpaperAppearanceBinding = .empty
    private(set) var loadedFolderURLs: [URL] = []
    private(set) var savedBindings: [(binding: WallpaperAppearanceBinding, folderURL: URL)] = []

    func loadBinding(for folderURL: URL) -> WallpaperAppearanceBinding {
        loadedFolderURLs.append(folderURL)
        return bindingToReturn
    }

    func saveBinding(_ binding: WallpaperAppearanceBinding, for folderURL: URL) {
        savedBindings.append((binding, folderURL))
        bindingToReturn = binding
    }
}
#endif
