import SwiftUI

struct WallpaperLibraryHeaderView: View {
    let folderName: String?
    let isApplyingWallpaper: Bool
    @Binding var isFolderImporterPresented: Bool
    @Binding var isSingleImageImporterPresented: Bool

    var body: some View {
        HStack(spacing: 12) {
            if let folderName {
                Label(folderName, systemImage: "folder")
                    .font(.headline)
                    .lineLimit(1)
            } else {
                Text("壁纸图库")
                    .font(.headline)
            }

            Spacer(minLength: 0)

            if isApplyingWallpaper {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在应用壁纸") // [VERIFY] 与可见任务状态一致
            }

            Menu("壁纸来源", systemImage: "photo.on.rectangle.angled") {
                Button(
                    "选择壁纸文件夹",
                    systemImage: "folder.badge.plus",
                    action: presentFolderImporter
                )
                SingleWallpaperPickerView(
                    isImporterPresented: $isSingleImageImporterPresented
                )
            }
            .accessibilityIdentifier("wallpaper.source.menu")
            .accessibilityAction(named: "选择壁纸文件夹", presentFolderImporter)
            .accessibilityAction(named: "选择单张壁纸", presentSingleImageImporter)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func presentFolderImporter() {
        isFolderImporterPresented = true
    }

    private func presentSingleImageImporter() {
        isSingleImageImporterPresented = true
    }
}
