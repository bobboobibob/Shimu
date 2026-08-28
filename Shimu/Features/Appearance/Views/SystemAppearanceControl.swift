import SwiftUI

struct SystemAppearanceControl: View {
    @Environment(ShimuAppModel.self) private var appModel

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("系统外观", systemImage: "circle.lefthalf.filled")
                    .font(.headline)

                Spacer(minLength: 0)

                if appModel.isChangingAppearance {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在切换系统外观") // [VERIFY] 与可见任务状态一致
                }
            }

            HStack(spacing: 10) {
                ForEach(SystemAppearanceMode.allCases) { mode in
                    SystemAppearanceModeButton(mode: mode)
                }
            }

            if appModel.systemAppearanceMode == nil, appModel.appearanceError == nil {
                Text("首次选择时会请求系统自动化权限。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let error = appModel.appearanceError {
                VStack(alignment: .leading, spacing: 6) {
                    Label("无法切换系统外观", systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .bold()
                    Text(error.message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("重试", systemImage: "arrow.clockwise", action: retry)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("appearance.retry")
                }
            }
        }
        .alert(
            "允许时幕切换系统外观？",
            isPresented: $appModel.isShowingAppearancePermissionExplanation
        ) {
            Button("取消", role: .cancel, action: appModel.cancelAppearanceAutomationExplanation)
            Button("继续", action: confirmExplanation)
        } message: {
            Text("时幕需要控制 System Events，才能把桌面切换为浅色或深色模式。系统将在下一步询问是否允许。")
        }
        .task {
            await appModel.refreshSystemAppearance()
        }
    }

    private func retry() {
        Task { @MainActor in
            await appModel.retryAppearanceChange()
        }
    }

    private func confirmExplanation() {
        Task { @MainActor in
            await appModel.confirmAppearanceAutomationExplanation()
        }
    }
}
