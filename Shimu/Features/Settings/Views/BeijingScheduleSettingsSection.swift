import SwiftUI

struct BeijingScheduleSettingsSection: View {
    @Environment(ShimuAppModel.self) private var appModel
    @AppStorage(BeijingWallpaperSchedulePreference.key)
    private var isScheduleEnabled = BeijingWallpaperSchedulePreference.defaultValue

    var body: some View {
        Section("定时切换") {
            Toggle("按北京时间切换外观和壁纸", isOn: $isScheduleEnabled)
                .accessibilityIdentifier("settings.beijingSchedule.toggle")
                .onChange(of: isScheduleEnabled) {
                    appModel.syncWallpaperSchedule()
                }

            Text("每天北京时间 08:00 切为浅色，21:30 切为深色。壁纸在对应分组中按图库顺序轮换，时幕会单独记住你手动选过的壁纸。如果当前时段还没切换，开启后会立即切换。睡眠或值守时错过的切换，会在唤醒或结束值守后按当前时段补上。")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if isScheduleEnabled, let message = appModel.scheduledFailureMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.beijingSchedule.error")
            }
        }
    }
}
