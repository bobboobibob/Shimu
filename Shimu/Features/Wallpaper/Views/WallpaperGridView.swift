import SwiftUI

struct WallpaperGridView: View {
    @Environment(ShimuAppModel.self) private var appModel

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
                    .contentShape(.dragPreview, .rect(cornerRadius: 8))
                    .draggable(WallpaperReorderPayload(sourceURL: item.url))
                    .modifier(
                        WallpaperReorderDropTarget(
                            isEnabled: !isApplying && items.count > 1
                        ) { payload, placement in
                            handleDrop(payload, relativeTo: item.id, placement: placement)
                        }
                    )
                }
            }
            .padding(12)
        }
        .accessibilityIdentifier("wallpaper.grid")
    }

    private func handleDrop(
        _ payload: WallpaperReorderPayload,
        relativeTo targetID: WallpaperItem.ID,
        placement: WallpaperMovePlacement
    ) {
        let sourceID = payload.sourceURL.standardizedFileURL
        let destinationID = targetID.standardizedFileURL
        guard sourceID != destinationID,
              items.contains(where: { $0.id == sourceID }),
              items.contains(where: { $0.id == destinationID })
        else {
            return
        }

        appModel.moveWallpaper(
            id: sourceID,
            relativeTo: destinationID,
            placement: placement
        )
    }
}
