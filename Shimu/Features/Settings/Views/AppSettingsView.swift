import SwiftUI

struct AppSettingsView: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(WallpaperAppearanceFollowPreference.key)
    private var isAppearanceFollowEnabled = WallpaperAppearanceFollowPreference.defaultValue
    @AppStorage(WallpaperSpaceSynchronizationPreference.key)
    private var isSynchronizationEnabled = WallpaperSpaceSynchronizationPreference.defaultValue
    @AppStorage(WallpaperAllSpacesPreference.key)
    private var isAllSpacesEnabled = WallpaperAllSpacesPreference.defaultValue

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsSectionCard("外观与壁纸") {
                SettingsToggleRow(title: "壁纸与深浅色外观联动", subtitle: "右键壁纸可设为浅色或深色专用",
                                  isOn: $isAppearanceFollowEnabled)
                    .help("右键壁纸可设为浅色或深色专用；系统或手动切外观时自动应用对应分组壁纸")
                Divider().padding(.horizontal, 12)
                BeijingScheduleSettingsSection()
                Divider().padding(.horizontal, 12)
                Button(action: openAppearanceSettings) {
                    HStack {
                        Text("系统外观设置")
                        Spacer()
                        Image(systemName: "arrow.up.forward")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("打开系统外观设置")
                .accessibilityIdentifier("settings.appearance.open")
            }

            SettingsSectionCard("多桌面空间") {
                SettingsToggleRow(title: "进入空间时同步壁纸", isOn: $isSynchronizationEnabled)
                Divider().padding(.horizontal, 12)
                SettingsToggleRow(title: "换壁纸时应用到所有空间", subtitle: "会短暂重启系统壁纸服务，桌面可能微闪",
                                  isOn: $isAllSpacesEnabled)
                    .help("等同于系统设置中的「在所有空间中显示」；换壁纸约 1 秒后会重启系统壁纸服务")
                    .accessibilityIdentifier("settings.allSpaces.toggle")
            }

            LaunchAtLoginSettingsSection()
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .background { SettingsWindowBackdrop() }
        .background {
            SettingsWindowConfigurator(title: "时幕设置")
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func openAppearanceSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Appearance-Settings.extension") else { return }
        openURL(url)
    }
}
