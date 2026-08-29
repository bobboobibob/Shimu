import SwiftUI

struct SystemAppearanceFeedbackView: View {
    @Environment(ShimuAppModel.self) private var appModel

    private var hasFeedback: Bool {
        (appModel.systemAppearanceMode == nil && appModel.appearanceError == nil)
            || appModel.isShowingAppearancePermissionExplanation
            || appModel.appearanceError != nil
    }

    var body: some View {
        if hasFeedback {
            VStack(alignment: .leading, spacing: 8) {
                if appModel.systemAppearanceMode == nil, appModel.appearanceError == nil {
                    Text("首次选择时会请求系统自动化权限。")
                        .font(.callout)
                        .foregroundStyle(.primary)
                }

                if appModel.isShowingAppearancePermissionExplanation {
                    GroupBox("允许时幕切换系统外观？") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("继续后，macOS 会询问是否允许时幕控制 System Events。允许后，时幕才能切换整台 Mac 的浅色或深色模式。")
                                .font(.callout)
                                .foregroundStyle(.primary)

                            HStack(spacing: 8) {
                                Spacer(minLength: 0)
                                Button(
                                    "取消",
                                    role: .cancel,
                                    action: appModel.cancelAppearanceAutomationExplanation
                                )
                                .frame(minWidth: 80, minHeight: 44)
                                .accessibilityIdentifier("appearance.permission.cancel")

                                Button("继续", action: confirmExplanation)
                                    .buttonStyle(.borderedProminent)
                                    .frame(minWidth: 80, minHeight: 44)
                                    .accessibilityIdentifier("appearance.permission.continue")
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("appearance.permission.explanation")
                }

                if let error = appModel.appearanceError {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("无法切换系统外观", systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .bold()
                        Text(error.message)
                            .font(.callout)
                            .foregroundStyle(.primary)
                        Button("重试", systemImage: "arrow.clockwise", action: retry)
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("appearance.retry")
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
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
