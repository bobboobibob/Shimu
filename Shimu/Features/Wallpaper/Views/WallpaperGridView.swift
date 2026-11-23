import SwiftUI

struct WallpaperGridView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(WallpaperAppearanceFollowPreference.key)
    private var isAppearanceFollowEnabled = WallpaperAppearanceFollowPreference.defaultValue
    @State private var reorderSession: WallpaperReorderSession?
    @State private var cancellationTask: Task<Void, Never>?
    @State private var targetedItemIDs: Set<WallpaperItem.ID> = []

    let items: [WallpaperItem]
    let selectedWallpaperURL: URL?
    let isApplying: Bool
    let thumbnailService: WallpaperThumbnailService

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]
    private let cancellationDelay = Duration.milliseconds(120)

    var body: some View {
        let displayedItems = displayedItems
        let bindings = appModel.appearanceBindings
        let currentAppearance = appModel.systemAppearanceMode
        let positionsByID = Dictionary(
            uniqueKeysWithValues: displayedItems.enumerated().map { ($0.element.id, $0.offset) }
        )

        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(displayedItems) { item in
                    let position = positionsByID[item.id] ?? 0
                    WallpaperCardView(
                        item: item,
                        isSelected: selectedWallpaperURL?.standardizedFileURL == item.url,
                        boundModes: bindings.modes(boundTo: item.displayName),
                        appearanceAfterApplying: isAppearanceFollowEnabled
                            ? bindings.targetAppearance(for: item.displayName, currentMode: currentAppearance)
                            : nil,
                        isApplying: isApplying,
                        thumbnailService: thumbnailService,
                        position: position,
                        itemCount: displayedItems.count,
                        firstItemID: displayedItems.first?.id,
                        previousItemID: position > 0 ? displayedItems[position - 1].id : nil,
                        nextItemID: position < displayedItems.count - 1
                            ? displayedItems[position + 1].id
                            : nil,
                        lastItemID: displayedItems.last?.id
                    )
                    .opacity(isSourcePlaceholder(item.id) ? 0 : 1)
                    .accessibilityHidden(isSourcePlaceholder(item.id))
                    .contentShape(.dragPreview, .rect(cornerRadius: 8))
                    .onDrag {
                        beginReordering(item)
                    }
                    .modifier(
                        WallpaperReorderDropTarget(
                            targetID: item.id,
                            isEnabled: canReorder,
                            sourceID: reorderSession?.sourceID,
                            hasPendingMove: reorderSession?.hasPendingMove == true,
                            onPreview: previewReorder,
                            onDrop: dropReorder,
                            onDropActivity: cancelScheduledCancellation,
                            onTargetingChanged: setTargeting
                        )
                    )
                }
            }
            .padding(12)
            .onDrop(
                of: [WallpaperReorderPayload.contentType],
                delegate: WallpaperReorderContainerDropDelegate(
                    isEnabled: canReorder,
                    sourceID: reorderSession?.sourceID,
                    hasPendingMove: reorderSession?.hasPendingMove == true,
                    onDropActivity: cancelScheduledCancellation,
                    onDropExited: scheduleCancellation,
                    onDrop: commitCurrentReorder
                )
            )
        }
        .accessibilityIdentifier("wallpaper.grid")
        .onChange(of: items.map(\.id)) {
            cancelReorder()
        }
        .onExitCommand(perform: cancelReorder)
        .onDisappear(perform: cancelReorder)
    }

    private var displayedItems: [WallpaperItem] {
        guard let reorderSession,
              let orderedItems = reorderSession.orderedItems(from: items)
        else {
            return items
        }
        return orderedItems
    }

    private var canReorder: Bool {
        !isApplying && items.count > 1
    }

    private func isSourcePlaceholder(_ id: WallpaperItem.ID) -> Bool {
        reorderSession?.hasPendingMove == true && reorderSession?.sourceID == id
    }

    private func beginReordering(_ item: WallpaperItem) -> NSItemProvider {
        let payload = WallpaperReorderPayload(sourceURL: item.url)
        guard canReorder,
              let provider = payload.makeItemProvider(),
              let session = WallpaperReorderSession(
                sourceID: item.id,
                itemIDs: items.map(\.id)
              )
        else {
            return NSItemProvider()
        }

        cancelScheduledCancellation()
        reorderSession = session
        return provider
    }

    private func previewReorder(
        relativeTo targetID: WallpaperItem.ID,
        placement: WallpaperMovePlacement
    ) {
        guard var session = reorderSession,
              session.preview(relativeTo: targetID, placement: placement)
        else { return }

        withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) {
            reorderSession = session
        }
    }

    private func dropReorder(
        relativeTo targetID: WallpaperItem.ID,
        placement: WallpaperMovePlacement
    ) -> Bool {
        guard var session = reorderSession else { return false }
        if targetID != session.sourceID {
            _ = session.preview(relativeTo: targetID, placement: placement)
        }
        return commitReorder(session)
    }

    private func commitCurrentReorder() -> Bool {
        guard let reorderSession else { return false }
        return commitReorder(reorderSession)
    }

    private func commitReorder(_ session: WallpaperReorderSession) -> Bool {
        guard canReorder,
              session.hasPendingMove,
              items.map(\.id) == session.originalItemIDs,
              let destination = session.destination,
              items.contains(where: { $0.id == session.sourceID }),
              items.contains(where: { $0.id == destination.targetID })
        else {
            cancelReorder()
            return false
        }

        appModel.moveWallpaper(
            id: session.sourceID,
            relativeTo: destination.targetID,
            placement: destination.placement
        )
        clearReorderState()
        return true
    }

    private func scheduleCancellation() {
        cancellationTask?.cancel()
        cancellationTask = Task { @MainActor in
            do {
                try await Task.sleep(for: cancellationDelay)
            } catch {
                return
            }
            cancellationTask = nil
            guard targetedItemIDs.isEmpty else { return }
            cancelReorder()
        }
    }

    private func cancelScheduledCancellation() {
        guard let pendingCancellation = cancellationTask else { return }
        pendingCancellation.cancel()
        cancellationTask = nil
    }

    private func cancelReorder() {
        let hasReorderState = reorderSession != nil || !targetedItemIDs.isEmpty
        cancelScheduledCancellation()
        guard hasReorderState else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) {
            reorderSession = nil
            targetedItemIDs.removeAll()
        }
    }

    private func clearReorderState() {
        cancelScheduledCancellation()
        reorderSession = nil
        targetedItemIDs.removeAll()
    }

    private func setTargeting(_ id: WallpaperItem.ID, _ isTargeted: Bool) {
        if isTargeted {
            if targetedItemIDs.insert(id).inserted {
                cancelScheduledCancellation()
            }
        } else {
            targetedItemIDs.remove(id)
        }
    }
}
