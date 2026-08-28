import SwiftUI

struct MenuBarRootView: View {
    @Environment(ShimuAppModel.self) private var appModel

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 16) {
            Label("时幕", systemImage: "photo.on.rectangle")
                .font(.title2)
                .bold()

            Text("选择一张图片，将它应用到所有当前显示器。")
                .font(.body)
                .foregroundStyle(.secondary)

            SingleWallpaperPickerView()

            if appModel.isApplyingWallpaper {
                ProgressView("正在应用壁纸…")
                    .controlSize(.small)
            }

            if let selectedWallpaperURL = appModel.selectedWallpaperURL {
                Label(selectedWallpaperURL.lastPathComponent, systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityElement(children: .combine)
            }

            Divider()

            Text("支持 JPEG、PNG 和 HEIC 静态图片")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(20)
        .frame(width: 360)
        .alert(
            appModel.presentedError?.title ?? "无法应用壁纸",
            isPresented: $appModel.isPresentingError
        ) { } message: {
            Text(appModel.presentedError?.message ?? "")
        }
    }
}
