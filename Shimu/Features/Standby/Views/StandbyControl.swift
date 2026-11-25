import SwiftUI

/// Footer control that starts standby and shows how to end it.
struct StandbyControl: View {
    private static let title = "值守模式"
    private static let systemImage = "sun.min"
    private static let explanation = "内建屏幕会调到最暗，外接显示器断开，窗口移到内建屏幕。Mac 不睡眠、不锁屏，AI 可以继续截屏和点按，这期间任何人都能使用这台 Mac。连按三下 Esc 即可恢复原来的亮度和显示器；也可以按键盘上的亮度键调亮屏幕，再点「结束值守」。"
    private static let permissionNote = "连按三下 Esc 退出需要「输入监控」权限：在「系统设置 → 隐私与安全性 → 输入监控」中打开时幕，再点一次值守。系统提示重新打开时幕时照做即可。如果开关已经打开仍看到这条提示，说明授权记录属于旧版本：在列表里选中时幕，点「−」删除，再点「去授权」重新添加。"
    private static let inputMonitoringSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    )

    private enum Prompt {
        /// Input Monitoring is off, so the Esc shortcut would not work yet.
        case permission
        /// First start with the shortcut available.
        case explanation
    }

    @Environment(StandbyController.self) private var standby
    @Environment(\.openURL) private var openURL
    @AppStorage("standbyExplained.v2") private var hasExplained = false
    @State private var prompt: Prompt?

    var body: some View {
        @Bindable var standby = standby

        content
            .alert(
                prompt == .permission ? "允许时幕识别 Esc" : Self.title,
                isPresented: isShowingPrompt,
                presenting: prompt
            ) { prompt in
                switch prompt {
                case .permission:
                    Button("去授权", action: openInputMonitoringSettings)
                    Button("仍然开始", action: confirm)
                    Button("取消", role: .cancel) { }
                case .explanation:
                    Button("开始值守", action: confirm)
                    Button("取消", role: .cancel) { }
                }
            } message: { prompt in
                switch prompt {
                case .permission:
                    Text("\(Self.permissionNote)\n\n\(Self.explanation)")
                case .explanation:
                    Text(Self.explanation)
                }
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
                .help(exitHint)
                .accessibilityIdentifier("standby.status")

            Button("结束值守", action: endStandby)
                .controlSize(.small)
                .help(exitHint)
                .accessibilityHint("恢复原来的亮度和显示器")
                .accessibilityIdentifier("standby.exit")
        }
    }

    private var exitHint: String {
        standby.isExitShortcutEnabled
            ? "连按三下 Esc 也能结束值守"
            : "连按三下 Esc 暂不可用，需要「输入监控」权限"
    }

    private var isShowingPrompt: Binding<Bool> {
        Binding(
            get: { prompt != nil },
            set: { isPresented in
                if !isPresented {
                    prompt = nil
                }
            }
        )
    }

    private func request() {
        if !standby.isExitShortcutAuthorized {
            prompt = .permission
        } else if !hasExplained {
            prompt = .explanation
        } else {
            start()
        }
    }

    private func confirm() {
        hasExplained = true
        start()
    }

    private func openInputMonitoringSettings() {
        standby.requestExitShortcutAuthorization()
        guard let url = Self.inputMonitoringSettingsURL else { return }
        openURL(url)
    }

    private func start() {
        Task {
            await standby.enter(.disconnectExternal)
        }
    }

    private func endStandby() {
        Task {
            await standby.exit()
        }
    }
}
