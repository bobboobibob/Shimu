import SwiftUI

struct MenuBarNavigationBar: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Binding var selection: MenuBarSection
    let chooseFolder: () -> Void
    let chooseSingleImage: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Picker("内容", selection: $selection) {
                ForEach(MenuBarSection.allCases) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .tag(section)
                        .accessibilityIdentifier("menubar.section.\(section.rawValue)")
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .accessibilityIdentifier("menubar.section.picker")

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
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
