import Foundation

#if DEBUG
@MainActor
final class WallpaperLibraryLoadingSpyingStub: WallpaperLibraryLoading {
    var restoreResultToReturn: WallpaperLibraryState = .noFolder
    var selectResultToReturn: WallpaperLibraryState = .noFolder
    var appearanceBindingToReturn: WallpaperAppearanceBinding = .empty
    var restoreHandler: (@MainActor () async -> WallpaperLibraryState)?
    var selectHandler: (@MainActor (URL) async -> WallpaperLibraryState)?
    private(set) var restoreCallCount = 0
    private(set) var selectedURLs: [URL] = []
    private(set) var persistedOrders: [[WallpaperItem]] = []
    private(set) var persistedAppearanceBindings: [WallpaperAppearanceBinding] = []

    func restoreFolder() async -> WallpaperLibraryState {
        restoreCallCount += 1
        if let restoreHandler {
            return await restoreHandler()
        }
        return restoreResultToReturn
    }

    func selectFolder(at url: URL) async -> WallpaperLibraryState {
        selectedURLs.append(url)
        if let selectHandler {
            return await selectHandler(url)
        }
        return selectResultToReturn
    }

    func persistOrder(_ items: [WallpaperItem]) {
        persistedOrders.append(items)
    }

    func loadAppearanceBinding() -> WallpaperAppearanceBinding {
        appearanceBindingToReturn
    }

    func persistAppearanceBinding(_ binding: WallpaperAppearanceBinding) {
        persistedAppearanceBindings.append(binding)
        appearanceBindingToReturn = binding
    }
}
#endif
