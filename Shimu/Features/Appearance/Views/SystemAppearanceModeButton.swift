import SwiftUI

struct SystemAppearanceModeButton: View {
    @Environment(ShimuAppModel.self) private var appModel
    let mode: SystemAppearanceMode

    private var isSelected: Bool {
        appModel.systemAppearanceMode == mode
    }

    var body: some View {
        Button(action: requestModeChange) {
            VStack(spacing: 4) {
                Label(mode.title, systemImage: mode.systemImage)
                if isSelected {
                    Text("当前")
                        .font(.caption)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .frame(minWidth: 100, minHeight: 44)
        .disabled(appModel.isGlobalSystemWriteInProgress)
        .accessibilityValue(isSelected ? "当前模式" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("appearance.\(mode.rawValue)")
    }

    private func requestModeChange() {
        Task { @MainActor in
            await appModel.requestAppearanceChange(mode)
        }
    }
}
