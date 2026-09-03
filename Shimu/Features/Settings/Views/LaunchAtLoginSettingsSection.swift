import SwiftUI

struct LaunchAtLoginSettingsSection: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = LaunchAtLoginSettingsModel.live()

    var body: some View {
        @Bindable var model = model

        Section("通用") {
            Toggle("登录时自动启动", isOn: requestedEnabled)
                .disabled(model.isUnavailable)
                .accessibilityIdentifier("settings.launchAtLogin.toggle")

            Text("开启后，时幕会在你登录 Mac 时自动启动。")
                .font(.callout)
                .foregroundStyle(.secondary)

            if model.requiresApproval {
                Label(
                    "还需要在系统设置的登录项中允许时幕。",
                    systemImage: "exclamationmark.triangle"
                )

                Button(
                    "打开登录项设置",
                    systemImage: "gear",
                    action: model.openSystemLoginItemsSettings
                )
                .accessibilityIdentifier("settings.launchAtLogin.openSystemSettings")
            } else if model.isUnavailable {
                Label(
                    "当前无法读取登录项状态，请重新打开设置或检查 App 安装。",
                    systemImage: "exclamationmark.circle"
                )
                .foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: model.refresh)
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            model.refresh()
        }
        .alert(
            model.presentedError?.title ?? "无法更改登录启动",
            isPresented: $model.isPresentingError
        ) {
            Button("好", role: .cancel, action: model.dismissError)
        } message: {
            Text(model.presentedError?.message ?? "")
        }
    }

    private var requestedEnabled: Binding<Bool> {
        Binding(
            get: { model.isRequestedEnabled },
            set: { model.setRequestedEnabled($0) }
        )
    }
}
