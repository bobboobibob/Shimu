import CoreGraphics
import SwiftUI

struct DesktopSceneCardView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var thumbnail: CGImage?

    let scene: DesktopScene

    private var isUnavailable: Bool {
        appModel.unavailableSceneIDs.contains(scene.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: applyScene) {
                VStack(alignment: .leading, spacing: 6) {
                    Group {
                        if isUnavailable {
                            DesktopSceneUnavailableView()
                        } else if let thumbnail {
                            Image(decorative: thumbnail, scale: 1)
                                .resizable()
                                .scaledToFill()
                                .accessibilityIgnoresInvertColors()
                        } else {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .frame(width: 132, height: 72)
                    .background(.quaternary)
                    .clipShape(.rect(cornerRadius: 8))

                    Text(scene.name)
                        .font(.callout)
                        .bold()
                        .lineLimit(1)

                    Label(scene.appearance.title, systemImage: scene.appearance.systemImage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(width: 132, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(isUnavailable || appModel.isGlobalSystemWriteInProgress)
            .accessibilityLabel(scene.name)
            .accessibilityValue("\(scene.appearance.title)模式\(isUnavailable ? "，图片不可用" : "")")
            .accessibilityHint(isUnavailable ? "可编辑或删除这个组合" : "应用壁纸和系统外观")
            .accessibilityAction(named: "编辑组合", editScene)
            .accessibilityAction(named: "删除组合", requestDeletion)
            .accessibilityIdentifier("scene.card.\(scene.id.uuidString)")

            Menu("组合操作", systemImage: "ellipsis.circle") {
                Button("编辑组合", systemImage: "pencil", action: editScene)
                Button("删除组合", systemImage: "trash", role: .destructive, action: requestDeletion)
            }
            .disabled(appModel.isGlobalSystemWriteInProgress)
            .accessibilityInputLabels(["\(scene.name)组合操作", "组合操作"])
            .accessibilityAction(named: "编辑组合", editScene)
            .accessibilityAction(named: "删除组合", requestDeletion)
            .accessibilityIdentifier("scene.menu.\(scene.id.uuidString)")
        }
        .padding(8)
        .background(.quaternary, in: .rect(cornerRadius: 10))
        .task(id: scene.wallpaperBookmark) {
            thumbnail = nil
            let image = await appModel.desktopScenePreview(for: scene)
            guard !Task.isCancelled else { return }
            thumbnail = image
        }
    }

    private func applyScene() {
        Task { @MainActor in
            await appModel.applyDesktopScene(scene)
        }
    }

    private func editScene() {
        appModel.beginEditingDesktopScene(scene)
    }

    private func requestDeletion() {
        appModel.requestDesktopSceneDeletion(scene)
    }
}
