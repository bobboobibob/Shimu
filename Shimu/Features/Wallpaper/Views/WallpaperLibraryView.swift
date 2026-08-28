import SwiftUI
import UniformTypeIdentifiers

struct WallpaperLibraryView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var isFolderImporterPresented = false
    @State private var isSingleImageImporterPresented = false

    var body: some View {
        VStack(spacing: 0) {
            WallpaperLibraryHeaderView(
                folderName: appModel.wallpaperLibraryState.folderName,
                isApplyingWallpaper: appModel.isApplyingWallpaper,
                isFolderImporterPresented: $isFolderImporterPresented,
                isSingleImageImporterPresented: $isSingleImageImporterPresented
            )

            Divider()

            WallpaperLibraryContentView(
                state: appModel.wallpaperLibraryState,
                selectedWallpaperURL: appModel.selectedWallpaperURL,
                isApplyingWallpaper: appModel.isGlobalSystemWriteInProgress,
                thumbnailService: appModel.thumbnailService,
                isFolderImporterPresented: $isFolderImporterPresented
            )
        }
        .task {
            await appModel.restoreWallpaperLibraryIfNeeded()
        }
        .fileImporter(
            isPresented: $isFolderImporterPresented,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false,
            onCompletion: handleFolderSelection
        )
        .fileDialogMessage("选择一个存放壁纸的文件夹")
        .fileDialogConfirmationLabel("选择壁纸文件夹")
        .fileImporter(
            isPresented: $isSingleImageImporterPresented,
            allowedContentTypes: [.jpeg, .png, .heic],
            allowsMultipleSelection: false,
            onCompletion: handleSingleImageSelection
        )
        .fileDialogMessage("选择一张要设为桌面壁纸的图片")
        .fileDialogConfirmationLabel("使用这张图片")
    }

    private func handleFolderSelection(_ result: Result<[URL], any Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                appModel.presentFileSelectionError(for: CocoaError(.fileReadUnknown))
                return
            }
            Task { @MainActor in
                await appModel.selectWallpaperFolder(at: url)
            }
        case .failure(let error):
            appModel.presentFileSelectionError(for: error)
        }
    }

    private func handleSingleImageSelection(_ result: Result<[URL], any Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                appModel.presentFileSelectionError(for: CocoaError(.fileReadUnknown))
                return
            }
            Task { @MainActor in
                await appModel.applyWallpaper(at: url)
            }
        case .failure(let error):
            appModel.presentFileSelectionError(for: error)
        }
    }
}
