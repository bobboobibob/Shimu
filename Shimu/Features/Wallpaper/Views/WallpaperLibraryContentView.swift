import SwiftUI

struct WallpaperLibraryContentView: View {
    let state: WallpaperLibraryState
    let selectedWallpaperURL: URL?
    let isApplyingWallpaper: Bool
    let thumbnailService: WallpaperThumbnailService
    @Binding var isFolderImporterPresented: Bool

    var body: some View {
        switch state {
        case .noFolder:
            WallpaperLibraryEmptyView(
                title: "选择壁纸文件夹",
                systemImage: "folder.badge.plus",
                message: "时幕只读取文件夹第一层的 JPEG、PNG 和 HEIC 图片。",
                isFolderImporterPresented: $isFolderImporterPresented
            )
        case .loading:
            ProgressView("正在载入壁纸…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(_, let items):
            WallpaperGridView(
                items: items,
                selectedWallpaperURL: selectedWallpaperURL,
                isApplying: isApplyingWallpaper,
                thumbnailService: thumbnailService
            )
        case .empty:
            WallpaperLibraryEmptyView(
                title: "没有可用壁纸",
                systemImage: "photo.on.rectangle.angled",
                message: "该文件夹第一层没有可读取的 JPEG、PNG 或 HEIC 图片。",
                isFolderImporterPresented: $isFolderImporterPresented
            )
        case .permissionLost:
            WallpaperLibraryEmptyView(
                title: "需要重新授权",
                systemImage: "folder.badge.questionmark",
                message: "时幕已无法访问这个文件夹，请重新选择。",
                isFolderImporterPresented: $isFolderImporterPresented
            )
        case .failed(let failure):
            WallpaperLibraryEmptyView(
                title: "无法载入图库",
                systemImage: "exclamationmark.triangle",
                message: failure.message,
                isFolderImporterPresented: $isFolderImporterPresented
            )
        }
    }
}
