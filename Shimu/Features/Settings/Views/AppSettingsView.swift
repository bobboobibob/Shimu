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

                Text("在壁纸库中右键任意壁纸，可将它设为浅色或深色外观壁纸。将 macOS 外观设为「自动」后，每次系统切换深浅色，时幕都会换上对应壁纸。")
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
