import SwiftUI

struct WallpaperLibraryView: View {
    @Environment(ShimuAppModel.self) private var appModel
    let chooseFolder: () -> Void

    var body: some View {
        WallpaperLibraryContentView(
            state: appModel.wallpaperLibraryState,
            selectedWallpaperURL: appModel.selectedWallpaperURL,
            isApplyingWallpaper: appModel.isGlobalSystemWriteInProgress,
            thumbnailService: appModel.thumbnailService,
            chooseFolder: chooseFolder
        )
        .task {
            await appModel.restoreWallpaperLibraryIfNeeded()
        }
    }
}
