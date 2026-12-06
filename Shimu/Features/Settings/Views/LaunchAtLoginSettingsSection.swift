import SwiftUI

struct LaunchAtLoginSettingsSection: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = LaunchAtLoginSettingsModel.live()

    var body: some View {
        @Bindable var model = model

        SettingsSectionCard("通用") {
            SettingsToggleRow(title: "登录时自动启动", isOn: requestedEnabled)
                .accessibilityIdentifier("settings.launchAtLogin.toggle")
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
