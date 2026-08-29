import SwiftUI

struct WallpaperSourceMenu: View {
    let folderName: String?
    let chooseFolder: () -> Void
    let chooseSingleImage: () -> Void

    private var helpText: String {
        if let folderName {
            "壁纸来源：\(folderName)"
        } else {
            "壁纸来源"
        }
    }

    var body: some View {
        Menu {
            Button(
                "选择壁纸文件夹",
                systemImage: "folder.badge.plus",
                action: chooseFolder
            )
            Button(
                "选择单张图片",
                systemImage: "photo.badge.plus",
                action: chooseSingleImage
            )
        } label: {
            Label("壁纸来源", systemImage: "folder")
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .menuStyle(.borderlessButton)
        .help(helpText)
        .accessibilityLabel("壁纸来源") // [VERIFY] 与可见文件夹图标和菜单内容一致
        .accessibilityValue(folderName ?? "未选择文件夹")
        .accessibilityInputLabels(["壁纸来源", "选择壁纸文件夹", "选择单张图片"])
        .accessibilityIdentifier("wallpaper.source.menu")
        .accessibilityAction(named: "选择壁纸文件夹", chooseFolder)
        .accessibilityAction(named: "选择单张壁纸", chooseSingleImage)
    }
}
