import SwiftUI

struct AppSettingsView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @AppStorage(BeijingWallpaperSchedule.enabledKey) private var isScheduleEnabled = false
    @Environment(\.openURL) private var openURL
    @AppStorage(WallpaperAppearanceFollowPreference.key)
    private var isAppearanceFollowEnabled = WallpaperAppearanceFollowPreference.defaultValue
    @AppStorage(WallpaperSpaceSynchronizationPreference.key)
    private var isSynchronizationEnabled = WallpaperSpaceSynchronizationPreference.defaultValue
    @AppStorage(WallpaperAllSpacesPreference.key)
    private var isAllSpacesEnabled = WallpaperAllSpacesPreference.defaultValue

    private static let appearanceSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Appearance-Settings.extension"
    )
    private static let followToggleTitle: LocalizedStringKey = "壁纸与深浅色外观联动"

    var body: some View {
        Form {
            LaunchAtLoginSettingsSection()

            Section("定时切换") {
                Toggle("按北京时间切换外观和壁纸", isOn: $isScheduleEnabled)
                    .onChange(of: isScheduleEnabled) { appModel.syncWallpaperSchedule() }
                Text("08:00 切为浅色，21:30 切为深色。壁纸按对应分组的图库顺序轮换。睡眠期间错过的切换会在唤醒后按当前时段补上。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if isScheduleEnabled, let message = appModel.scheduledFailureMessage {
                    Text(message)
                        .font(.callout)
                }
            }

            Section("外观跟随") {
                Toggle(
                    Self.followToggleTitle,
                    isOn: $isAppearanceFollowEnabled
                )
                .accessibilityLabel(Text(Self.followToggleTitle))

                Text("在壁纸库中右键壁纸，勾选「用于浅色外观」或「用于深色外观」。每种外观都可选多张。点选只勾了一种外观的壁纸，系统会随之切换外观。系统切换外观时，若当前壁纸适用就继续使用，否则优先换回该外观上次用过的壁纸。")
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

                Toggle(
                    "换壁纸时应用到所有桌面空间",
                    isOn: $isAllSpacesEnabled
                )
                .accessibilityIdentifier("settings.allSpaces.toggle")

                Text("效果等同于在系统设置中打开「在所有空间中显示」，切到其他桌面时不再看到旧壁纸。时幕会在换壁纸约 1 秒后重启系统壁纸服务，桌面可能闪一下。若 macOS 更新后不再适用，时幕会停止修改，只在进入桌面空间时同步。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
