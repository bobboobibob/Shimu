import SwiftUI

struct AppSettingsView: View {
    @AppStorage(WallpaperSpaceSynchronizationPreference.key)
    private var isSynchronizationEnabled = WallpaperSpaceSynchronizationPreference.defaultValue

    var body: some View {
        Form {
            LaunchAtLoginSettingsSection()

            Section("桌面空间同步") {
                Toggle(
                    "进入桌面空间时自动同步壁纸",
                    isOn: $isSynchronizationEnabled
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("同步范围")
                        .font(.headline)

                    Label(
                        "进入普通桌面空间时，时幕会自动同步最后一次成功选择的壁纸。",
                        systemImage: "display.2"
                    )

                    Label(
                        "未访问的空间不会立即更新，Mission Control 缩略图可能在进入后才变化。",
                        systemImage: "rectangle.stack"
                    )

                    Text("无需开启 macOS 的“在所有空间中显示”。首次升级后，请先从时幕成功切换一次壁纸或组合，以建立持续访问图片所需的书签。")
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
