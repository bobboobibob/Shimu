import SwiftUI

struct SystemAppearanceControl: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var selectedMode: SystemAppearanceMode?

    var body: some View {
        HStack(spacing: 6) {
            Picker("系统外观", selection: $selectedMode) {
                ForEach(SystemAppearanceMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.systemImage)
                        .tag(mode as SystemAppearanceMode?)
                        .accessibilityIdentifier("appearance.\(mode.rawValue)")
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.small)
            .disabled(appModel.isGlobalSystemWriteInProgress)
            .accessibilityIdentifier("appearance.picker")

            if appModel.isChangingAppearance {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在切换系统外观") // [VERIFY] 与可见任务状态一致
            }
        }
        .task {
            await appModel.refreshSystemAppearance()
        }
        .onChange(of: appModel.systemAppearanceMode, initial: true) { _, mode in
            selectedMode = mode
        }
        .onChange(of: selectedMode) { _, mode in
            requestModeChange(mode)
        }
    }

    private func requestModeChange(_ mode: SystemAppearanceMode?) {
        guard let mode, mode != appModel.systemAppearanceMode else { return }
        selectedMode = appModel.systemAppearanceMode
        Task { @MainActor in
            await appModel.requestAppearanceChange(mode)
        }
    }
}
