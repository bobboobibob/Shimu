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
        let positionsByID = Dictionary(
            uniqueKeysWithValues: items.enumerated().map { ($0.element.id, $0.offset) }
        )

        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(items) { item in
                    let position = positionsByID[item.id] ?? 0
                    WallpaperCardView(
                        item: item,
                        isSelected: selectedWallpaperURL?.standardizedFileURL == item.url,
                        isApplying: isApplying,
                        thumbnailService: thumbnailService,
                        position: position,
                        itemCount: items.count,
                        firstItemID: items.first?.id,
                        previousItemID: position > 0 ? items[position - 1].id : nil,
                        nextItemID: position < items.count - 1 ? items[position + 1].id : nil,
                        lastItemID: items.last?.id
                    )
                }
            }
            .padding(12)
        }
        .accessibilityIdentifier("wallpaper.grid")
    }
}
