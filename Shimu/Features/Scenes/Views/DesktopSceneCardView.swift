import CoreGraphics
import SwiftUI

struct DesktopSceneCardView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var thumbnail: CGImage?
    @State private var isHovering = false
    @FocusState private var isMenuFocused: Bool

    let scene: DesktopScene

    private var isUnavailable: Bool {
        appModel.unavailableSceneIDs.contains(scene.id)
    }

    private var showsContextualControls: Bool {
        isHovering || isMenuFocused
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: applyScene) {
                HStack(spacing: 10) {
                    ZStack(alignment: .bottomTrailing) {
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
                        .frame(width: 64, height: 36)
                        .background(.quaternary)
                        .compositingGroup()
                        .clipShape(.rect(cornerRadius: 6))

                        Image(systemName: scene.appearance.systemImage)
                            .font(.caption)
                            .padding(3)
                            .background(.thickMaterial, in: .circle)
                            .accessibilityHidden(true)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(scene.name)
                            .font(.callout)
                            .bold()
                            .lineLimit(1)

                        Text(sceneDescription)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "play.circle")
                        .font(.title3)
                        .opacity(showsContextualControls ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .padding(.leading, 8)
                .padding(.vertical, 8)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .disabled(isUnavailable || appModel.isGlobalSystemWriteInProgress)
            .help(isUnavailable ? "图片不可用" : "应用 \(scene.name)")
            .accessibilityLabel(scene.name)
            .accessibilityValue("\(scene.appearance.title)模式\(isUnavailable ? "，图片不可用" : "")")
            .accessibilityHint(isUnavailable ? "可编辑或删除这个组合" : "应用壁纸和系统外观")
            .accessibilityIdentifier("scene.card.\(scene.id.uuidString)")

            Menu {
                Button("编辑组合", systemImage: "pencil", action: editScene)
                Button(
                    "删除组合",
                    systemImage: "trash",
                    role: .destructive,
                    action: requestDeletion
                )
            } label: {
                Label("组合操作", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .opacity(showsContextualControls ? 1 : 0)
            .disabled(appModel.isGlobalSystemWriteInProgress)
            .focused($isMenuFocused)
            .help("\(scene.name) 组合操作")
            .accessibilityLabel("\(scene.name) 组合操作") // [VERIFY] 使用可见组合名区分同名菜单
            .accessibilityInputLabels([
                "\(scene.name) 组合操作",
                "\(scene.name)组合操作",
                "组合操作",
            ])
            .accessibilityIdentifier("scene.menu.\(scene.id.uuidString)")
        }
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(.quaternary)
                .opacity(showsContextualControls ? 1 : 0)
        }
        .onHover { isHovering = $0 }
        .task(id: scene.wallpaperBookmark) {
            thumbnail = nil
            let image = await appModel.desktopScenePreview(for: scene)
            guard !Task.isCancelled else { return }
            thumbnail = image
        }
    }

    private var sceneDescription: String {
        if isUnavailable {
            "图片不可用 · \(scene.appearance.title)外观"
        } else {
            "壁纸 + \(scene.appearance.title)外观"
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
