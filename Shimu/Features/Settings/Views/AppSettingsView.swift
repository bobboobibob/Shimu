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
            }
        }
        .formStyle(.grouped)
        .scenePadding()
        .frame(width: 420)
    }
}
