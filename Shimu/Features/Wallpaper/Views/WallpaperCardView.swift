import CoreGraphics
import SwiftUI

struct WallpaperCardView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var thumbnail: CGImage?
    @State private var hasThumbnailFailure = false
    /// The appearance badge only shows under the pointer so the grid stays clean.
    @State private var isHovering = false

    let item: WallpaperItem
    let isSelected: Bool
    let boundModes: Set<SystemAppearanceMode>
    let appearanceAfterApplying: SystemAppearanceMode?
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService
    let position: Int
    let itemCount: Int
    let firstItemID: WallpaperItem.ID?
    let previousItemID: WallpaperItem.ID?
    let nextItemID: WallpaperItem.ID?
    let lastItemID: WallpaperItem.ID?

    private var accessibilityName: String {
        item.url.deletingPathExtension().lastPathComponent
    }

    private var bindingSystemImage: String? {
        switch (boundModes.contains(.light), boundModes.contains(.dark)) {
        case (true, true): "circle.lefthalf.filled"
        case (true, false): SystemAppearanceMode.light.systemImage
        case (false, true): SystemAppearanceMode.dark.systemImage
        case (false, false): nil
        }
    }

    var body: some View {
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
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .padding(5)
                            .background(.thickMaterial, in: .circle)
                            .padding(6)
                            .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    Group {
                        if isHovering, let bindingSystemImage {
                            Image(systemName: bindingSystemImage)
                                .font(.caption)
                                .symbolVariant(.fill)
                                .foregroundStyle(.primary)
                                .padding(5)
                                .background(.thickMaterial, in: .circle)
                                .padding(6)
                                .transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.15), value: isHovering)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .compositingGroup()
                .clipShape(.rect(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
                }
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .disabled(isApplying)
        .accessibilityLabel("\(accessibilityName) 壁纸") // [VERIFY] 保留可识别的文件名并去掉扩展名噪音
        .accessibilityInputLabels([item.displayName, accessibilityName])
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(applyHint)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("wallpaper.card.\(item.displayName)")
        .contextMenu {
            Toggle(
                assignmentMenuTitle(for: .light),
                systemImage: SystemAppearanceMode.light.systemImage,
                isOn: assignmentBinding(for: .light)
            )
            .disabled(isApplying)
            Toggle(
                assignmentMenuTitle(for: .dark),
                systemImage: SystemAppearanceMode.dark.systemImage,
                isOn: assignmentBinding(for: .dark)
            )
            .disabled(isApplying)
            Divider()

            Button("移到最前", systemImage: "arrow.up.to.line", action: moveToStart)
                .disabled(previousItemID == nil)
            Button("向前移动", systemImage: "arrow.up", action: moveBackward)
                .disabled(previousItemID == nil)
            Button("向后移动", systemImage: "arrow.down", action: moveForward)
                .disabled(nextItemID == nil)
            Button("移到最后", systemImage: "arrow.down.to.line", action: moveToEnd)
                .disabled(nextItemID == nil)
        }
        .accessibilityActions {
            Button(assignmentActionTitle(for: .light)) { toggleAssignment(for: .light) }
            Button(assignmentActionTitle(for: .dark)) { toggleAssignment(for: .dark) }
            Button("移到最前", action: moveToStart)
                .disabled(previousItemID == nil)
            Button("向前移动", action: moveBackward)
                .disabled(previousItemID == nil)
            Button("向后移动", action: moveForward)
                .disabled(nextItemID == nil)
            Button("移到最后", action: moveToEnd)
                .disabled(nextItemID == nil)
        }
        .task(id: item.thumbnailCacheKey) {
            let image = await thumbnailService.thumbnail(for: item, maxPixelSize: 400)
            guard !Task.isCancelled else { return }
            thumbnail = image
            hasThumbnailFailure = image == nil
        }
    }

    private var accessibilityValue: String {
        var components: [String] = []
        if isSelected {
            components.append("当前壁纸")
        } else if hasThumbnailFailure {
            components.append("预览不可用")
        }
        switch (boundModes.contains(.light), boundModes.contains(.dark)) {
        case (true, true): components.append("浅色与深色外观壁纸")
        case (true, false): components.append("浅色外观壁纸")
        case (false, true): components.append("深色外观壁纸")
        case (false, false): break
        }
        components.append("第 \(position + 1) 张，共 \(itemCount) 张")
        return components.joined(separator: "，")
    }

    private var applyHint: String {
        guard let appearanceAfterApplying else { return "设为桌面壁纸" }
        return "设为桌面壁纸，并将系统切换为\(appearanceAfterApplying.title)外观"
    }

    private func assignmentMenuTitle(for mode: SystemAppearanceMode) -> String {
        "用于\(mode.title)外观"
    }

    private func assignmentActionTitle(for mode: SystemAppearanceMode) -> String {
        boundModes.contains(mode) ? "移出\(mode.title)外观壁纸" : "加入\(mode.title)外观壁纸"
    }

    private func assignmentBinding(for mode: SystemAppearanceMode) -> Binding<Bool> {
        Binding(
            get: { boundModes.contains(mode) },
            set: { appModel.setAppearanceAssignment($0, for: item, mode: mode) }
        )
    }

    private func toggleAssignment(for mode: SystemAppearanceMode) {
        appModel.setAppearanceAssignment(!boundModes.contains(mode), for: item, mode: mode)
    }

    private func applyWallpaper() {
        Task { @MainActor in
            await appModel.applyWallpaper(at: item.url)
        }
    }

    private func moveToStart() {
        guard let firstItemID else { return }
        appModel.moveWallpaper(id: item.id, relativeTo: firstItemID, placement: .before)
    }

    private func moveBackward() {
        guard let previousItemID else { return }
        appModel.moveWallpaper(id: item.id, relativeTo: previousItemID, placement: .before)
    }

    private func moveForward() {
        guard let nextItemID else { return }
        appModel.moveWallpaper(id: item.id, relativeTo: nextItemID, placement: .after)
    }

    private func moveToEnd() {
        guard let lastItemID else { return }
        appModel.moveWallpaper(id: item.id, relativeTo: lastItemID, placement: .after)
    }
}
