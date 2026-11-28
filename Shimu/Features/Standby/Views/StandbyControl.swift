import SwiftUI

/// Footer control that starts standby in one of two modes and shows how to end it.
struct StandbyControl: View {
    private static let title = "值守模式"
    private static let systemImage = "sun.min"
    private static let permissionNote = "连按三下 Esc 退出需要「输入监控」权限：在「系统设置 → 隐私与安全性 → 输入监控」中打开时幕，再点一次值守。系统提示重新打开时幕时照做即可。如果开关已经打开仍看到这条提示，说明授权记录属于旧版本：在列表里选中时幕，点「−」删除，再点「去授权」重新添加。"
    private static let inputMonitoringSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    )

    private enum Prompt: Equatable {
        /// Input Monitoring is off, so the Esc shortcut would not work yet.
        case permission(StandbyMode)
        /// First start of this mode with the shortcut available.
        case explanation(StandbyMode)

        var mode: StandbyMode {
            switch self {
            case .permission(let mode), .explanation(let mode): mode
            }
        }
    }

    @Environment(StandbyController.self) private var standby
    @Environment(\.openURL) private var openURL
    @AppStorage("standbyExplained.v2") private var hasExplainedDisconnect = false
    @AppStorage("standbyDimAllExplained.v1") private var hasExplainedDimAll = false
    @Environment(\.dismiss) private var dismiss
    @State private var prompt: Prompt?
    @State private var menuBarWindow = MenuBarWindowBox()
    @State private var dismissAfterStart = false
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        @Bindable var standby = standby

        ZStack { content }
            .background {
                MenuBarWindowAccessor(box: menuBarWindow)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onChange(of: standby.presentedIssue) { _, issue in
                if issue == nil { dismissPanelIfReady() }
            }
            .onChange(of: prompt) { _, prompt in
                if prompt == nil { dismissPanelIfReady() }
            }
            .onDisappear {
                dismissAfterStart = false
                dismissTask?.cancel()
                dismissTask = nil
            }
            .alert(
                promptTitle,
                isPresented: isShowingPrompt,
                presenting: prompt
            ) { prompt in
                switch prompt {
                case .permission(let mode):
                    Button("去授权", action: openInputMonitoringSettings)
                    Button("仍然开始") { confirm(mode) }
                    Button("取消", role: .cancel) { }
                case .explanation(let mode):
                    Button("开始值守") { confirm(mode) }
                    Button("取消", role: .cancel) { }
                }
            } message: { prompt in
                switch prompt {
                case .permission(let mode):
                    Text("\(Self.permissionNote)\n\n\(mode.explanation)")
                case .explanation(let mode):
                    Text(mode.explanation)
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
            startMenu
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

    private var startMenu: some View {
        Menu {
            Button(
                disconnectMenuTitle,
                systemImage: StandbyMode.disconnectExternal.systemImage
            ) {
                request(.disconnectExternal)
            }
            .disabled(!standby.isBuiltInDisplayActive)
            .accessibilityIdentifier("standby.start.disconnectExternal")

            Button(
                StandbyMode.dimAll.title,
                systemImage: StandbyMode.dimAll.systemImage
            ) {
                request(.dimAll)
            }
            .accessibilityIdentifier("standby.start.dimAll")
        } label: {
            Label(Self.title, systemImage: Self.systemImage)
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("值守模式：屏幕调到最暗，让 AI 继续工作")
        .accessibilityLabel(Self.title) // [VERIFY] 与按钮图标和菜单内容一致
        .accessibilityInputLabels([Self.title, "开始值守", StandbyMode.dimAll.title])
        .accessibilityIdentifier("standby.start")
    }

    private var disconnectMenuTitle: String {
        standby.isBuiltInDisplayActive
            ? StandbyMode.disconnectExternal.title
            : "\(StandbyMode.disconnectExternal.title)（合盖时不可用）"
    }

    private var activeStatus: some View {
        HStack(spacing: 8) {
            Label("值守中", systemImage: Self.systemImage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .help(exitHint)
                .accessibilityValue(standby.mode?.title ?? "")
                .accessibilityIdentifier("standby.status")

            Button("结束值守", action: endStandby)
                .controlSize(.small)
                .help(exitHint)
                .accessibilityHint("恢复原来的亮度和显示器")
                .accessibilityIdentifier("standby.exit")
        }
    }

    private var exitHint: String {
        let mode = standby.mode.map { "\($0.title)中。" } ?? ""
        return standby.isExitShortcutEnabled
            ? "\(mode)连按三下 Esc 也能结束值守"
            : "\(mode)连按三下 Esc 暂不可用，需要「输入监控」权限"
    }

    private var promptTitle: String {
        switch prompt {
        case .permission: "允许时幕识别 Esc"
        case .explanation(let mode): mode.title
        case nil: ""
        }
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

    private func hasExplained(_ mode: StandbyMode) -> Bool {
        switch mode {
        case .disconnectExternal: hasExplainedDisconnect
        case .dimAll: hasExplainedDimAll
        }
    }

    private func request(_ mode: StandbyMode) {
        if !standby.isExitShortcutAuthorized {
            prompt = .permission(mode)
        } else if !hasExplained(mode) {
            prompt = .explanation(mode)
        } else {
            start(mode)
        }
    }

    private func confirm(_ mode: StandbyMode) {
        switch mode {
        case .disconnectExternal: hasExplainedDisconnect = true
        case .dimAll: hasExplainedDimAll = true
        }
        start(mode)
    }

    private func openInputMonitoringSettings() {
        standby.requestExitShortcutAuthorization()
        guard let url = Self.inputMonitoringSettingsURL else { return }
        openURL(url)
    }

    private func start(_ mode: StandbyMode) {
        dismissAfterStart = true
        Task {
            await standby.enter(mode)
            if standby.state == .active {
                dismissPanelIfReady()
            } else {
                dismissAfterStart = false
            }
        }
    }

    private func dismissPanelIfReady() {
        guard dismissAfterStart, standby.state == .active,
              standby.presentedIssue == nil, prompt == nil,
              let window = menuBarWindow.window, window.isVisible,
              !window.styleMask.contains(.titled) else { return }
        #if DEBUG
        guard !ShimuUITestConfiguration.isEnabled else { return }
        #endif

        dismissAfterStart = false
        dismiss()
        dismissTask?.cancel()
        dismissTask = Task { @MainActor [weak window] in
            await Task.yield()
            guard !Task.isCancelled, let window, window.isVisible,
                  menuBarWindow.window === window, standby.state == .active,
                  standby.presentedIssue == nil else { return }
            window.close()
        }
    }

    private func endStandby() {
        Task {
            await standby.exit()
        }
    }
}

private extension StandbyMode {
    var title: String {
        switch self {
        case .disconnectExternal: "断开外接屏"
        case .dimAll: "全部调暗"
        }
    }

    var systemImage: String {
        switch self {
        case .disconnectExternal: "rectangle.on.rectangle.slash"
        case .dimAll: "sun.min"
        }
    }

    var explanation: String {
        switch self {
        case .disconnectExternal:
            "内建屏幕会调到最暗，外接显示器断开，窗口移到内建屏幕。Mac 保持唤醒，AI 可以继续截屏和点按，这期间任何人都能使用这台 Mac。合盖、锁屏或睡眠会自动结束值守，开盖或解锁后会恢复外接显示器。连按三下 Esc 也能结束值守，或按亮度键调亮屏幕，再点「结束值守」。"
        case .dimAll:
            "所有亮着的屏幕都调到最暗：内建屏幕调到最低亮度，外接显示器的背光调到最低，不断开任何显示器。适合合上盖子、只用外接显示器的时候；有人中途打开盖子，内建屏幕亮起后也会立刻调暗，值守继续。合盖使用请保持接通电源，否则 Mac 会睡眠。Mac 不睡眠、不锁屏，AI 可以继续截屏和点按，这期间任何人都能使用这台 Mac。连按三下 Esc 即可恢复原来的亮度；也可以按亮度键调亮屏幕，再点「结束值守」。"
        }
    }
}
