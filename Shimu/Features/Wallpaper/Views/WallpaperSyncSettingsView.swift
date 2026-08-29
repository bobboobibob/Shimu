import SwiftUI

struct WallpaperSyncSettingsView: View {
    var body: some View {
        Form {
            Section("桌面空间同步") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("当前桌面范围")
                        .font(.headline)

                    Label(
                        "时幕会把壁纸应用到当前连接显示器的当前桌面。",
                        systemImage: "display.2"
                    )

                    Label(
                        "macOS 不向 App 提供未访问桌面空间的公开枚举接口。",
                        systemImage: "rectangle.stack"
                    )

                    Text("macOS 会在 App 更换壁纸后重置“在所有空间中显示”。当前版本不依赖该系统开关。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .scenePadding()
        .frame(width: 420)
    }
}
