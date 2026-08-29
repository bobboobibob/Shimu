import AppKit
import SwiftUI

struct MenuBarFooterView: View {
    private var version: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    var body: some View {
        HStack(spacing: 8) {
            if let version {
                Text("v\(version)")
                    .font(.caption)
                    .foregroundStyle(.primary)
            }

            Spacer(minLength: 0)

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
        }
        .padding(.horizontal, 12)
    }

    private func terminateApplication() {
        NSApplication.shared.terminate(nil)
    }
}
