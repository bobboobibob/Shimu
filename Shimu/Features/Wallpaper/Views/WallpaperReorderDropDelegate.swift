import SwiftUI

struct WallpaperReorderDropDelegate: DropDelegate {
    let targetID: WallpaperItem.ID
    let targetSize: CGSize
    let isEnabled: Bool
    let sourceID: WallpaperItem.ID?
    let hasPendingMove: Bool
    let onPreview: (WallpaperItem.ID, WallpaperMovePlacement) -> Void
    let onDrop: (WallpaperItem.ID, WallpaperMovePlacement) -> Bool
    let onTargetingChanged: (Bool) -> Void
    let onDropActivity: () -> Void

    func validateDrop(info: DropInfo) -> Bool {
        acceptsDrop(info)
    }

    func dropEntered(info: DropInfo) {
        guard acceptsDrop(info), let placement = placement(at: info.location) else { return }
        onDropActivity()
        onTargetingChanged(targetID != sourceID)
        if targetID != sourceID {
            onPreview(targetID, placement)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard acceptsDrop(info), let placement = placement(at: info.location) else {
            onTargetingChanged(false)
            return DropProposal(operation: .forbidden)
        }

        onDropActivity()
        onTargetingChanged(targetID != sourceID)
        if targetID != sourceID {
            onPreview(targetID, placement)
        }
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        onTargetingChanged(false)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard acceptsDrop(info),
              let placement = placement(at: info.location),
              targetID != sourceID || hasPendingMove
        else {
            onTargetingChanged(false)
            return false
        }

        onDropActivity()
        let didDrop = onDrop(targetID, placement)
        onTargetingChanged(false)
        return didDrop
    }

    static func placement(
        at location: CGPoint,
        targetHeight: CGFloat
    ) -> WallpaperMovePlacement? {
        guard targetHeight > 0 else { return nil }
        return location.y < targetHeight / 2 ? .before : .after
    }

    private func acceptsDrop(_ info: DropInfo) -> Bool {
        isEnabled
            && sourceID != nil
            && info.hasItemsConforming(to: [WallpaperReorderPayload.contentType])
    }

    private func placement(at location: CGPoint) -> WallpaperMovePlacement? {
        Self.placement(at: location, targetHeight: targetSize.height)
    }
}
