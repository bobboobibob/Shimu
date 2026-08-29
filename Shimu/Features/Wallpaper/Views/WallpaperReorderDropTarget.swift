import SwiftUI

struct WallpaperReorderDropTarget: ViewModifier {
    @State private var targetSize: CGSize = .zero
    @State private var isTargeted = false

    let targetID: WallpaperItem.ID
    let isEnabled: Bool
    let sourceID: WallpaperItem.ID?
    let hasPendingMove: Bool
    let onPreview: (WallpaperItem.ID, WallpaperMovePlacement) -> Void
    let onDrop: (WallpaperItem.ID, WallpaperMovePlacement) -> Bool
    let onDropActivity: () -> Void
    let onTargetingChanged: (WallpaperItem.ID, Bool) -> Void

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { size in
                if size != targetSize {
                    targetSize = size
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.accentColor, lineWidth: 2)
                    .opacity(isTargeted ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onDrop(
                of: [WallpaperReorderPayload.contentType],
                delegate: WallpaperReorderDropDelegate(
                    targetID: targetID,
                    targetSize: targetSize,
                    isEnabled: isEnabled,
                    sourceID: sourceID,
                    hasPendingMove: hasPendingMove,
                    onPreview: onPreview,
                    onDrop: onDrop,
                    onTargetingChanged: setTargeted,
                    onDropActivity: onDropActivity
                )
            )
    }

    private func setTargeted(_ targeted: Bool) {
        if targeted != isTargeted {
            isTargeted = targeted
            onTargetingChanged(targetID, targeted)
        }
    }
}
