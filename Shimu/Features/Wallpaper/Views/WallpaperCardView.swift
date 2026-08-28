import CoreGraphics
import SwiftUI

struct WallpaperCardView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var thumbnail: CGImage?
    @State private var hasThumbnailFailure = false

    let item: WallpaperItem
    let isSelected: Bool
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService

    private var accessibilityName: String {
        item.url.deletingPathExtension().lastPathComponent
    }

    var body: some View {
        VStack(spacing: 6) {
            Button(action: applyWallpaper) {
                VStack(alignment: .leading, spacing: 8) {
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
                    .frame(maxWidth: .infinity)
                    .frame(height: 88)
                    .background(.quaternary)
                    .clipShape(.rect(cornerRadius: 8))

                    Text(item.displayName)
                        .font(.callout)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if isSelected {
                        Label("当前壁纸", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(8)
                .background(.quaternary, in: .rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
                }
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .disabled(isApplying)
            .accessibilityLabel("\(accessibilityName) 壁纸") // [VERIFY] 保留可识别的文件名并去掉扩展名噪音
            .accessibilityInputLabels([item.displayName, accessibilityName])
            .accessibilityValue(isSelected ? "当前壁纸" : "")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("wallpaper.card.\(item.displayName)")

            Button("存为组合", systemImage: "plus.rectangle.on.rectangle", action: createScene)
                .frame(minHeight: 44)
                .disabled(isApplying)
                .accessibilityIdentifier("wallpaper.scene.create.\(item.displayName)")
        }
        .task(id: item.thumbnailCacheKey) {
            let image = await thumbnailService.thumbnail(for: item, maxPixelSize: 400)
            guard !Task.isCancelled else { return }
            thumbnail = image
            hasThumbnailFailure = image == nil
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
