import SwiftUI

struct SystemAppearanceControl: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Environment(\.openURL) private var openURL
    @AppStorage(WallpaperAppearanceFollowPreference.key)
    private var isAppearanceFollowEnabled = WallpaperAppearanceFollowPreference.defaultValue

    private static let wallpaperSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension"
    )

    var body: some View {
        HStack(spacing: 6) {
            if appModel.isChangingAppearance {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在切换系统外观") // [VERIFY] 与可见任务状态一致
            }

            Button(action: openWallpaperSettings) {
                Label("打开系统壁纸设置", systemImage: "slider.horizontal.3")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("打开系统壁纸设置")
            .accessibilityLabel("打开系统壁纸设置") // [VERIFY] 与按钮的系统跳转目标一致
            .accessibilityInputLabels(["打开系统壁纸设置", "壁纸设置"])
            .accessibilityIdentifier("system.wallpaper.settings")

            Button(action: toggleAppearance) {
                Label("切换系统外观", systemImage: appearanceSystemImage)
                    .labelStyle(.iconOnly)
                    .symbolVariant(.fill)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(appModel.isGlobalSystemWriteInProgress || targetMode == nil)
            .help(appearanceToggleHint)
            .accessibilityLabel("系统外观") // [VERIFY] 与单一切换控件的用户意图一致
            .accessibilityValue(appearanceAccessibilityValue)
            .accessibilityHint(appearanceToggleHint)
            .accessibilityInputLabels(["切换系统外观", "系统外观"])
            .accessibilityIdentifier("appearance.toggle")
        }
        .task {
            await appModel.refreshSystemAppearance()
        }
    }

    private var targetMode: SystemAppearanceMode? {
        switch appModel.systemAppearanceMode {
        case .light: .dark
        case .dark: .light
        case nil: nil
        }
    }

    private var appearanceSystemImage: String {
        appModel.systemAppearanceMode?.systemImage ?? "circle.lefthalf.filled"
    }

    private var appearanceAccessibilityValue: String {
        guard let mode = appModel.systemAppearanceMode else { return "正在读取" }
        return "\(mode.title)模式"
    }

    private var appearanceToggleHint: String {
        guard let targetMode else { return "正在读取当前系统外观" }
        return isAppearanceFollowEnabled && appModel.canApplyBoundWallpaper(for: targetMode)
            ? "切换为\(targetMode.title)模式并应用对应壁纸"
            : "切换为\(targetMode.title)模式"
    }

    private func toggleAppearance() {
        guard let targetMode else { return }
        Task { @MainActor in
            await appModel.requestAppearanceChange(targetMode)
        }
    }

    private func openWallpaperSettings() {
        guard let url = Self.wallpaperSettingsURL else { return }
        openURL(url)
    }
}
