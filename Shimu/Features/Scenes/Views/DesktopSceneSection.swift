import SwiftUI

struct DesktopSceneSection: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Binding var selectedSection: MenuBarSection

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 8) {
            if appModel.isApplyingScene {
                ProgressView("正在应用组合…")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if appModel.desktopScenes.isEmpty {
                ContentUnavailableView {
                    Label("还没有组合", systemImage: "rectangle.3.group")
                } description: {
                    Text("在壁纸库中选择一张图片并存为组合。")
                } actions: {
                    Button("前往壁纸库", systemImage: "photo.on.rectangle", action: openWallpapers)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("scene.empty.open-wallpapers")
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(appModel.desktopScenes) { scene in
                            DesktopSceneCardView(scene: scene)
                        }
                    }
                }
            }

            if let status = appModel.desktopSceneStatus {
                Label(status.message, systemImage: statusSystemImage(status))
                    .font(.callout)
                    .foregroundStyle(.primary)
            }

            if let error = appModel.desktopSceneStoreError {
                Label(error.message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.primary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scene.section")
        .task {
            await appModel.loadDesktopScenesIfNeeded()
        }
        .confirmationDialog(
            "删除组合？",
            isPresented: $appModel.isPresentingSceneDeletion,
            presenting: appModel.scenePendingDeletion
        ) { scene in
            Button("删除“\(scene.name)”", role: .destructive) {
                delete(scene)
            }
            Button("取消", role: .cancel) { }
        } message: { _ in
            Text("这只会删除组合，不会删除原始壁纸。当前桌面状态不会改变。")
        }
    }

    private func delete(_ scene: DesktopScene) {
        Task { @MainActor in
            await appModel.deleteDesktopScene(scene)
        }
    }

    private func openWallpapers() {
        selectedSection = .wallpapers
    }

    private func statusSystemImage(_ status: DesktopSceneStatus) -> String {
        switch status {
        case .applied:
            "checkmark.circle"
        case .appliedMetadataSaveFailed, .failedAndRestored:
            "exclamationmark.circle"
        case .failedAndRollbackIncomplete:
            "exclamationmark.triangle"
        }
    }
}
