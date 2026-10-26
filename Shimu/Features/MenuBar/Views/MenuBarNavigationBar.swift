import SwiftUI

struct MenuBarNavigationBar: View {
    @Environment(ShimuAppModel.self) private var appModel
    let chooseFolder: () -> Void
    let chooseSingleImage: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("壁纸库")
                .font(.headline)
                .accessibilityIdentifier("wallpaper.library.title")

            Spacer(minLength: 0)

            if appModel.isApplyingWallpaper {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在应用壁纸") // [VERIFY] 与可见任务状态一致
            }

            WallpaperSourceMenu(
                folderName: appModel.wallpaperLibraryState.folderName,
                chooseFolder: chooseFolder,
                chooseSingleImage: chooseSingleImage
            )

            Button(action: refreshWallpaperLibrary) {
                Label("刷新壁纸文件夹", systemImage: "arrow.clockwise")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!appModel.canRefreshWallpaperLibrary)
            .help("刷新壁纸文件夹")
            .accessibilityLabel("刷新壁纸文件夹") // [VERIFY] 与真实动作和帮助文本一致
            .accessibilityInputLabels(["刷新壁纸文件夹", "刷新壁纸", "重新扫描文件夹"])
            .accessibilityIdentifier("wallpaper.library.refresh")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func refreshWallpaperLibrary() {
        Task { @MainActor in
            await appModel.refreshWallpaperLibrary()
        }
    }
}
