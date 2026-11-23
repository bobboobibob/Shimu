import AppKit
import SwiftUI

struct MenuBarFooterView: View {
    @Environment(\.openSettings) private var openSettings
    @Environment(StandbyController.self) private var standby

    var body: some View {
        HStack(spacing: 8) {
            Button(action: presentSettings) {
                Label("设置", systemImage: "gear")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("设置")
            .accessibilityLabel("设置") // [VERIFY] 与设置入口和帮助文案一致
            .accessibilityInputLabels(["设置", "打开设置"])
            .accessibilityIdentifier("app.settings")

            Spacer(minLength: 0)

            StandbyControl()

            Button(action: terminateApplication) {
                Label("退出时幕", systemImage: "power")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("退出时幕")
            .accessibilityLabel("退出时幕") // [VERIFY] 与退出动作和帮助文案一致
            .accessibilityInputLabels(["退出时幕", "退出"])
            .accessibilityIdentifier("app.quit")
            .disabled(standby.state.isTransitioning)
        }
        .padding(.horizontal, 12)
    }

    private func presentSettings() {
        NSApplication.shared.activate()
        openSettings()
    }

    private func terminateApplication() {
        Task { @MainActor in
            guard !standby.state.isTransitioning else { return }
            await standby.exit()
            NSApplication.shared.terminate(nil)
        }
    }
}
