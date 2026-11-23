import SwiftUI

/// Footer control that starts standby from a menu and shows how to end it.
struct StandbyControl: View {
    @Environment(StandbyController.self) private var standby
    @AppStorage("standbyScreensOffExplained.v1") private var hasExplainedScreensOff = false
    @AppStorage("standbyDimmedExplained.v1") private var hasExplainedDimmed = false
    @State private var modePendingConfirmation: StandbyMode?

    var body: some View {
        @Bindable var standby = standby

        content
            .alert(
                modePendingConfirmation?.title ?? "",
                isPresented: isConfirmingMode,
                presenting: modePendingConfirmation
            ) { mode in
                Button("开始\(mode.title)") {
                    confirm(mode)
                }
                Button("取消", role: .cancel) { }
            } message: { mode in
                Text(mode.explanation)
            }
            .alert(
                standby.presentedIssue?.title ?? "",
                isPresented: $standby.isPresentingIssue
            ) { } message: {
                Text(standby.presentedIssue?.message ?? "")
            }
    }

    @ViewBuilder
    private var content: some View {
        switch standby.state {
        case .inactive:
            startMenu
        case .entering(let mode), .exiting(let mode):
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text(mode.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("正在切换\(mode.title)") // [VERIFY] 与可见进度状态一致
            .accessibilityIdentifier("standby.progress")
        case .active(let mode):
            activeStatus(for: mode)
        }
    }

    private var startMenu: some View {
        Menu {
            ForEach(StandbyMode.allCases) { mode in
                Section(mode.audience) {
                    Button(mode.title, systemImage: mode.systemImage) {
                        request(mode)
                    }
                    .accessibilityIdentifier("standby.start.\(mode.rawValue)")
                }
            }
        } label: {
            Label("值守模式", systemImage: "moon.zzz")
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .menuStyle(.borderlessButton)
        .help("值守模式：降低功耗，让 AI 继续工作")
        .accessibilityLabel("值守模式") // [VERIFY] 与菜单图标和菜单内容一致
        .accessibilityInputLabels(["值守模式", "熄屏值守", "暗屏值守"])
        .accessibilityIdentifier("standby.menu")
    }

    private func activeStatus(for mode: StandbyMode) -> some View {
        HStack(spacing: 8) {
            Label(mode.activeTitle, systemImage: mode.systemImage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("standby.status")

            Button("结束值守", action: endStandby)
                .controlSize(.small)
                .accessibilityHint("恢复原来的亮度和显示器")
                .accessibilityIdentifier("standby.exit")
        }
    }

    private var isConfirmingMode: Binding<Bool> {
        Binding(
            get: { modePendingConfirmation != nil },
            set: { isPresented in
                if !isPresented {
                    modePendingConfirmation = nil
                }
            }
        )
    }

    private func hasExplained(_ mode: StandbyMode) -> Bool {
        switch mode {
        case .screensOff: hasExplainedScreensOff
        case .dimmed: hasExplainedDimmed
        }
    }

    private func request(_ mode: StandbyMode) {
        if hasExplained(mode) {
            start(mode)
        } else {
            modePendingConfirmation = mode
        }
    }

    private func confirm(_ mode: StandbyMode) {
        switch mode {
        case .screensOff: hasExplainedScreensOff = true
        case .dimmed: hasExplainedDimmed = true
        }
        start(mode)
    }

    private func start(_ mode: StandbyMode) {
        Task {
            await standby.enter(mode)
        }
    }

    private func endStandby() {
        Task {
            await standby.exit()
        }
    }
}
