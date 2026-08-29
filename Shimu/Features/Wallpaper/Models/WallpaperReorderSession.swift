import Foundation

nonisolated struct WallpaperReorderSession: Equatable, Sendable {
    let sourceID: WallpaperItem.ID
    let originalItemIDs: [WallpaperItem.ID]
    private(set) var previewItemIDs: [WallpaperItem.ID]
    private(set) var targetID: WallpaperItem.ID?
    private(set) var placement: WallpaperMovePlacement?

    var destination: (targetID: WallpaperItem.ID, placement: WallpaperMovePlacement)? {
        guard let targetID, let placement else { return nil }
        return (targetID, placement)
    }

    var hasPendingMove: Bool {
        previewItemIDs != originalItemIDs
    }

    init?(sourceID: WallpaperItem.ID, itemIDs: [WallpaperItem.ID]) {
        guard itemIDs.count > 1,
              Set(itemIDs).count == itemIDs.count,
              itemIDs.contains(sourceID)
        else {
            return nil
        }

        self.sourceID = sourceID
        self.originalItemIDs = itemIDs
        self.previewItemIDs = itemIDs
    }

    @discardableResult
    mutating func preview(
        relativeTo targetID: WallpaperItem.ID,
        placement: WallpaperMovePlacement
    ) -> Bool {
        guard targetID != sourceID,
              originalItemIDs.contains(targetID)
        else {
            return false
        }

        guard self.targetID != targetID || self.placement != placement else { return false }

        var reorderedIDs = originalItemIDs
        guard let sourceIndex = reorderedIDs.firstIndex(of: sourceID) else { return false }
        reorderedIDs.remove(at: sourceIndex)
        guard let targetIndex = reorderedIDs.firstIndex(of: targetID) else { return false }

        let insertionIndex = placement == .before ? targetIndex : targetIndex + 1
        reorderedIDs.insert(sourceID, at: insertionIndex)
        previewItemIDs = reorderedIDs
        self.targetID = targetID
        self.placement = placement
        return true
    }

    func orderedItems(from items: [WallpaperItem]) -> [WallpaperItem]? {
        guard items.map(\.id) == originalItemIDs else { return nil }

        let itemsByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        let orderedItems = previewItemIDs.compactMap { itemsByID[$0] }
        guard orderedItems.count == items.count else { return nil }
        return orderedItems
    }
}
