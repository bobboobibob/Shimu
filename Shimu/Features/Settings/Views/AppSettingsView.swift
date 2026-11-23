import SwiftUI

struct AppSettingsView: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(WallpaperAppearanceFollowPreference.key)
    private var isAppearanceFollowEnabled = WallpaperAppearanceFollowPreference.defaultValue
    @AppStorage(WallpaperSpaceSynchronizationPreference.key)
    private var isSynchronizationEnabled = WallpaperSpaceSynchronizationPreference.defaultValue

    private static let appearanceSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Appearance-Settings.extension"
    )
    private static let followToggleTitle: LocalizedStringKey = "系统外观变化时自动切换壁纸"

    var body: some View {
        Form {
            LaunchAtLoginSettingsSection()

            Section("外观跟随") {
                Toggle(
                    Self.followToggleTitle,
                    isOn: $isAppearanceFollowEnabled
                )
                .accessibilityLabel(Text(Self.followToggleTitle))

                Text("在壁纸库中右键壁纸，勾选「用于浅色外观」或「用于深色外观」。每种外观都可勾选多张。切换外观时，若当前壁纸适用，会继续使用。否则优先换回该外观上次用过的壁纸，首次使用时按图库顺序选择。将 macOS 外观设为「自动」即可随系统切换。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button("打开系统外观设置", action: openAppearanceSettings)
                    .accessibilityIdentifier("settings.appearance.open")
            }

            Section("桌面空间同步") {
                Toggle(
                    "进入桌面空间时自动同步壁纸",
                    isOn: $isSynchronizationEnabled
                )
            }
        }
        .formStyle(.grouped)
        .scenePadding()
        .frame(width: 420)
    }

    private func openAppearanceSettings() {
        guard let url = Self.appearanceSettingsURL else { return }
        openURL(url)
    }
}
