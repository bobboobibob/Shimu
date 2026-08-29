import SwiftUI

struct WallpaperReorderContainerDropDelegate: DropDelegate {
    let isEnabled: Bool
    let sourceID: WallpaperItem.ID?
    let hasPendingMove: Bool
    let onDropActivity: () -> Void
    let onDropExited: () -> Void
    let onDrop: () -> Bool

    func validateDrop(info: DropInfo) -> Bool {
        acceptsDrop(info)
    }

    func dropEntered(info: DropInfo) {
        if acceptsDrop(info) {
            onDropActivity()
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard acceptsDrop(info) else { return DropProposal(operation: .forbidden) }
        onDropActivity()
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        onDropExited()
    }

    func performDrop(info: DropInfo) -> Bool {
        guard acceptsDrop(info), hasPendingMove else { return false }
        onDropActivity()
        return onDrop()
    }

    private func acceptsDrop(_ info: DropInfo) -> Bool {
        isEnabled
            && sourceID != nil
            && info.hasItemsConforming(to: [WallpaperReorderPayload.contentType])
    }
}
