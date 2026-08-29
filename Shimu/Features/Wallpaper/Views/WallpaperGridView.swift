import SwiftUI

struct WallpaperGridView: View {
    let items: [WallpaperItem]
    let selectedWallpaperURL: URL?
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(items) { item in
                    WallpaperCardView(
                        item: item,
                        isSelected: selectedWallpaperURL?.standardizedFileURL == item.url,
                        isApplying: isApplying,
                        thumbnailService: thumbnailService
                    )
                }
            }
            .padding(12)
        }
        .accessibilityIdentifier("wallpaper.grid")
    }
}
