import SwiftUI

struct WallpaperGridView: View {
    let items: [WallpaperItem]
    let selectedWallpaperURL: URL?
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService

    private let columns = [
        GridItem(.adaptive(minimum: 120, maximum: 180), spacing: 12),
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(items) { item in
                    WallpaperCardView(
                        item: item,
                        isSelected: selectedWallpaperURL?.standardizedFileURL == item.url,
                        isApplying: isApplying,
                        thumbnailService: thumbnailService
                    )
                }
            }
            .padding(16)
        }
    }
}

