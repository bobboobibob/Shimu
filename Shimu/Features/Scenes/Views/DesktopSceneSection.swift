import SwiftUI

struct DesktopSceneSection: View {
    @Environment(ShimuAppModel.self) private var appModel

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("组合", systemImage: "rectangle.3.group")
                    .font(.headline)
                    .accessibilityIdentifier("scene.section")

                Spacer(minLength: 0)

                if appModel.isApplyingScene {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在应用组合") // [VERIFY] 与可见任务状态一致
                }
            }

            if appModel.desktopScenes.isEmpty {
                Text("在壁纸卡片中选择“存为组合”，即可一键切换壁纸和系统外观。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 10) {
                        ForEach(appModel.desktopScenes) { scene in
                            DesktopSceneCardView(scene: scene)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            if let status = appModel.desktopSceneStatus {
                Label(status.message, systemImage: statusSystemImage(status))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let error = appModel.desktopSceneStoreError {
                Label(error.message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            await appModel.loadDesktopScenesIfNeeded()
        }
        .sheet(item: $appModel.desktopSceneDraft, content: DesktopSceneEditorView.init)
        .confirmationDialog(
            "删除组合？",
            isPresented: $appModel.isPresentingSceneDeletion,
            presenting: appModel.scenePendingDeletion
        ) { scene in
            Button("删除“\(scene.name)”", role: .destructive) {
                delete(scene)
            }
            Button("取消", role: .cancel) { }
        } message: { scene in
            Text("这只会删除组合，不会删除原始壁纸。当前桌面状态不会改变。")
        }
    }

    private func delete(_ scene: DesktopScene) {
        Task { @MainActor in
            await appModel.deleteDesktopScene(scene)
        }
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
