import SwiftUI

/// Footer control that starts standby and shows how to end it.
struct StandbyControl: View {
    private static let title = "值守模式"
    private static let systemImage = "sun.min"
    private static let explanation = "内建屏幕调到最暗并保持解锁，外接显示器会断开，窗口会移到内建屏幕，Mac 不会睡眠，AI 可以继续截屏和点按。这期间任何人都能使用这台 Mac。点菜单栏里的「结束值守」恢复原来的亮度和显示器。"

    @Environment(StandbyController.self) private var standby
    @AppStorage("standbyDimmedExplained.v1") private var hasExplained = false
    @State private var isConfirming = false

    var body: some View {
        @Bindable var standby = standby

        content
            .alert(Self.title, isPresented: $isConfirming) {
                Button("开始值守", action: confirm)
                Button("取消", role: .cancel) { }
            } message: {
                Text(Self.explanation)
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
            startButton
        case .entering, .exiting:
            ProgressView()
                .controlSize(.small)
                .frame(width: 44, height: 44)
                .accessibilityLabel("正在切换值守模式") // [VERIFY] 与可见进度状态一致
                .accessibilityIdentifier("standby.progress")
        case .active:
            activeStatus
        }
    }

    private var startButton: some View {
        Button(action: request) {
            Label(Self.title, systemImage: Self.systemImage)
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("值守模式：屏幕调到最暗，让 AI 继续工作")
        .accessibilityLabel(Self.title) // [VERIFY] 与按钮图标和帮助文案一致
        .accessibilityInputLabels([Self.title, "开始值守"])
        .accessibilityIdentifier("standby.start")
    }

    private var activeStatus: some View {
        HStack(spacing: 8) {
            Label("值守中", systemImage: Self.systemImage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("standby.status")

            Button("结束值守", action: endStandby)
                .controlSize(.small)
                .accessibilityHint("恢复原来的亮度和显示器")
                .accessibilityIdentifier("standby.exit")
        }
    }

    private func request() {
        if hasExplained {
            start()
        } else {
            isConfirming = true
        }
    }

    private func confirm() {
        hasExplained = true
        start()
    }

    private func start() {
        Task {
            await standby.enter()
        }
    }

    private func endStandby() {
        Task {
            await standby.exit()
        }
    }
}
