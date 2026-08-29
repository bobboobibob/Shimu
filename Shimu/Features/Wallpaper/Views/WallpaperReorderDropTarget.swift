import SwiftUI

struct WallpaperReorderDropTarget: ViewModifier {
    @State private var targetSize: CGSize = .zero
    @State private var isTargeted = false

    let isEnabled: Bool
    let onDrop: (WallpaperReorderPayload, WallpaperMovePlacement) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            decorated(content)
                .dropDestination(
                    for: WallpaperReorderPayload.self,
                    isEnabled: isEnabled
                ) { payloads, session in
                    _ = handleDrop(payloads, location: session.location, size: session.size)
                }
                .onDropSessionUpdated(updateTargeting)
        } else {
            decorated(content)
                .dropDestination(for: WallpaperReorderPayload.self) { payloads, location in
                    handleDrop(payloads, location: location, size: targetSize)
                } isTargeted: { targeted in
                    setTargeted(isEnabled && targeted)
                }
        }
    }

    private func decorated(_ content: Content) -> some View {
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
    }

    private func handleDrop(
        _ payloads: [WallpaperReorderPayload],
        location: CGPoint,
        size: CGSize
    ) -> Bool {
        guard isEnabled,
              payloads.count == 1,
              let payload = payloads.first,
              size.height > 0
        else {
            setTargeted(false)
            return false
        }

        let placement: WallpaperMovePlacement = location.y < size.height / 2
            ? .before
            : .after
        onDrop(payload, placement)
        setTargeted(false)
        return true
    }

    @available(macOS 26.0, *)
    private func updateTargeting(_ session: DropSession) {
        switch session.phase {
        case .entering, .active:
            setTargeted(isEnabled)
        case .exiting, .ended, .dataTransferCompleted:
            setTargeted(false)
        @unknown default:
            setTargeted(false)
        }
    }

    private func setTargeted(_ targeted: Bool) {
        if targeted != isTargeted {
            isTargeted = targeted
        }
    }
}
