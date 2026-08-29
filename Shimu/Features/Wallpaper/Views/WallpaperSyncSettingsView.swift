import SwiftUI

struct WallpaperSyncSettingsView: View {
    @Environment(\.openURL) private var openURL

    private static let wallpaperSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension"
    )

    var body: some View {
        Form {
            Section("所有屏幕与桌面空间") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("统一所有屏幕与桌面空间")
                        .font(.headline)

                    Text("时幕会把壁纸应用到当前连接的所有显示器。")
                        .font(.body)

                    Text("若要让每个 Mission Control 桌面空间也保持一致，请在 macOS 壁纸设置中开启“在所有空间显示”。")
                        .font(.body)

                    Text("这是 macOS 管理的系统设置，只需开启一次。之后从时幕切换壁纸或应用组合时，系统会同步所有空间和显示器。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Button(
                    "打开系统壁纸设置",
                    systemImage: "gear",
                    action: openWallpaperSettings
                )
                .disabled(Self.wallpaperSettingsURL == nil)
            }
        }
        .formStyle(.grouped)
        .scenePadding()
        .frame(width: 420)
    }

    private func openWallpaperSettings() {
        guard let url = Self.wallpaperSettingsURL else { return }
        openURL(url)
    }
}
