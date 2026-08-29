import CoreGraphics
import SwiftUI

struct WallpaperCardView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var thumbnail: CGImage?
    @State private var hasThumbnailFailure = false
    @State private var isHovering = false
    @FocusState private var isCreateSceneFocused: Bool

    let item: WallpaperItem
    let isSelected: Bool
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService

    private var accessibilityName: String {
        item.url.deletingPathExtension().lastPathComponent
    }

    private var isCreateSceneVisible: Bool {
        isHovering || isCreateSceneFocused
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: applyWallpaper) {
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .background(.quaternary)
                    .overlay {
                        Group {
                            if let thumbnail {
                                Image(decorative: thumbnail, scale: 1)
                                    .resizable()
                                    .scaledToFill()
                                    .accessibilityIgnoresInvertColors()
                            } else if hasThumbnailFailure {
                                Image(systemName: "photo.badge.exclamationmark")
                                    .font(.title)
                                    .foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            } else {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                    }
                    .overlay(alignment: .bottomLeading) {
                        if isSelected {
                            Label("当前壁纸", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(.thickMaterial, in: .capsule)
                                .padding(6)
                        }
                    }
                    .compositingGroup()
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
                    }
            }
            .buttonStyle(.plain)
            .disabled(isApplying)
            .help(item.displayName)
            .accessibilityLabel("\(accessibilityName) 壁纸") // [VERIFY] 保留可识别的文件名并去掉扩展名噪音
            .accessibilityInputLabels([item.displayName, accessibilityName])
            .accessibilityValue(accessibilityValue)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("wallpaper.card.\(item.displayName)")

            Button(action: createScene) {
                Label("存为组合", systemImage: "plus.rectangle.on.rectangle")
                    .labelStyle(.iconOnly)
                    .padding(5)
                    .background(.thickMaterial, in: .rect(cornerRadius: 6))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
                    .opacity(isCreateSceneVisible ? 1 : 0)
            }
            .buttonStyle(.plain)
            .disabled(isApplying)
            .focused($isCreateSceneFocused)
            .help("将 \(item.displayName) 存为组合")
            .accessibilityLabel("存为组合") // [VERIFY] 与现有可见动作名称一致
            .accessibilityInputLabels(["存为组合", "将 \(accessibilityName) 存为组合"])
            .accessibilityIdentifier("wallpaper.scene.create.\(item.displayName)")
        }
        .onHover { isHovering = $0 }
        .task(id: item.thumbnailCacheKey) {
            let image = await thumbnailService.thumbnail(for: item, maxPixelSize: 400)
            guard !Task.isCancelled else { return }
            thumbnail = image
            hasThumbnailFailure = image == nil
        }
    }

    private var accessibilityValue: String {
        if isSelected {
            "当前壁纸"
        } else if hasThumbnailFailure {
            "预览不可用"
        } else {
            ""
        }
    }

    private func applyWallpaper() {
        Task { @MainActor in
            await appModel.applyWallpaper(at: item.url)
        }
    }

    private func createScene() {
        appModel.beginCreatingDesktopScene(from: item)
    }
}
