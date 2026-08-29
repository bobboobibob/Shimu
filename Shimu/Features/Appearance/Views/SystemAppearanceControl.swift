import SwiftUI

struct SystemAppearanceControl: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Environment(\.openURL) private var openURL

    private static let wallpaperSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension"
    )

    var body: some View {
        HStack(spacing: 6) {
            ForEach(SystemAppearanceMode.allCases) { mode in
                let isSelected = appModel.systemAppearanceMode == mode

                Button {
                    requestModeChange(mode)
                } label: {
                    Label(mode.title, systemImage: mode.systemImage)
                        .labelStyle(.iconOnly)
                        .symbolVariant(isSelected ? .fill : .none)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .background(
                    isSelected ? Color.accentColor.opacity(0.2) : .clear,
                    in: .rect(cornerRadius: 8)
                )
                .disabled(appModel.isGlobalSystemWriteInProgress)
                .help(mode.title)
                .accessibilityLabel(mode.title) // [VERIFY] 与用户可理解的外观名称一致
                .accessibilityInputLabels([mode.title])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("appearance.\(mode.rawValue)")
            }

            Button(action: openWallpaperSettings) {
                Label("打开系统壁纸设置", systemImage: "photo.on.rectangle.angled")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("打开系统壁纸设置")
            .accessibilityLabel("打开系统壁纸设置") // [VERIFY] 与按钮的系统跳转目标一致
            .accessibilityInputLabels(["打开系统壁纸设置", "壁纸设置"])
            .accessibilityIdentifier("system.wallpaper.settings")

            if appModel.isChangingAppearance {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在切换系统外观") // [VERIFY] 与可见任务状态一致
            }
        }
        .task {
            await appModel.refreshSystemAppearance()
        }
    }

    private func requestModeChange(_ mode: SystemAppearanceMode) {
        guard mode != appModel.systemAppearanceMode else { return }
        Task { @MainActor in
            await appModel.requestAppearanceChange(mode)
        }
    }

    private func openWallpaperSettings() {
        guard let url = Self.wallpaperSettingsURL else { return }
        openURL(url)
    }
}
