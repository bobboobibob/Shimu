import Foundation
import Testing
@testable import Shimu

@Suite("壁纸拖拽预览会话")
@MainActor
struct WallpaperReorderSessionTests {
    @Test("无效来源、重复 ID 和单项不创建会话")
    func rejectsInvalidInitialState() {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg"])
        let missingID = URL(fileURLWithPath: "/tmp/Wallpapers/missing.jpg")

        // When
        let missingSourceSession = WallpaperReorderSession(
            sourceID: missingID,
            itemIDs: items.map(\.id)
        )
        let duplicateSession = WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: [items[0].id, items[0].id]
        )
        let singleItemSession = WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: [items[0].id]
        )

        // Then
        #expect(missingSourceSession == nil)
        #expect(duplicateSession == nil)
        #expect(singleItemSession == nil)
    }

    @Test("末项可预览到首项之前")
    func previewsLastItemBeforeFirst() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[2].id,
            itemIDs: items.map(\.id)
        ))

        // When
        let didChange = session.preview(relativeTo: items[0].id, placement: .before)

        // Then
        #expect(didChange)
        #expect(session.previewItemIDs == [items[2].id, items[0].id, items[1].id])
        #expect(session.hasPendingMove)
    }

    @Test("首项可预览到末项之后")
    func previewsFirstItemAfterLast() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))

        // When
        session.preview(relativeTo: items[2].id, placement: .after)

        // Then
        #expect(session.previewItemIDs == [items[1].id, items[2].id, items[0].id])
        #expect(session.destination?.targetID == items[2].id)
        #expect(session.destination?.placement == .after)
    }

    @Test("连续经过非相邻目标不丢失或重复 ID")
    func preservesIDsAcrossMultiplePreviews() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg", "four.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[3].id,
            itemIDs: items.map(\.id)
        ))

        // When
        session.preview(relativeTo: items[0].id, placement: .before)
        session.preview(relativeTo: items[2].id, placement: .after)
        session.preview(relativeTo: items[1].id, placement: .before)

        // Then
        let expectedIDs = [items[0].id, items[3].id, items[1].id, items[2].id]
        #expect(session.previewItemIDs == expectedIDs)
        #expect(Set(session.previewItemIDs).count == items.count)
    }

    @Test("回拖时始终从原始快照重新计算")
    func recalculatesFromOriginalSnapshot() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg", "four.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))
        session.preview(relativeTo: items[3].id, placement: .after)

        // When
        session.preview(relativeTo: items[1].id, placement: .after)

        // Then
        #expect(session.previewItemIDs == [items[1].id, items[0].id, items[2].id, items[3].id])
    }

    @Test("重复目标与位置不产生新状态")
    func ignoresRepeatedDestination() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))
        let firstChange = session.preview(relativeTo: items[2].id, placement: .before)

        // When
        let repeatedChange = session.preview(relativeTo: items[2].id, placement: .before)

        // Then
        #expect(firstChange)
        #expect(repeatedChange == false)
        #expect(session.previewItemIDs == [items[1].id, items[0].id, items[2].id])
    }

    @Test("返回来源占位时保留最后有效目的地")
    func preservesDestinationOverSourcePlaceholder() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))
        session.preview(relativeTo: items[2].id, placement: .after)
        let expectedTargetID = session.destination?.targetID
        let expectedPlacement = session.destination?.placement
        let expectedIDs = session.previewItemIDs

        // When
        let didChange = session.preview(relativeTo: items[0].id, placement: .before)

        // Then
        #expect(didChange == false)
        #expect(session.destination?.targetID == expectedTargetID)
        #expect(session.destination?.placement == expectedPlacement)
        #expect(session.previewItemIDs == expectedIDs)
    }

    @Test("无效目标不改变会话")
    func ignoresMissingTarget() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))
        session.preview(relativeTo: items[2].id, placement: .after)
        let previousIDs = session.previewItemIDs
        let previousTargetID = session.destination?.targetID
        let previousPlacement = session.destination?.placement
        let missingID = URL(fileURLWithPath: "/tmp/Wallpapers/missing.jpg")

        // When
        let didChange = session.preview(relativeTo: missingID, placement: .before)

        // Then
        #expect(didChange == false)
        #expect(session.previewItemIDs == previousIDs)
        #expect(session.destination?.targetID == previousTargetID)
        #expect(session.destination?.placement == previousPlacement)
    }

    @Test("原顺序目的地不标记待提交移动")
    func doesNotMarkUnchangedOrderAsPending() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))

        // When
        session.preview(relativeTo: items[1].id, placement: .before)

        // Then
        #expect(session.hasPendingMove == false)
        #expect(session.previewItemIDs == items.map(\.id))
    }

    @Test("只为未变更的完整图库生成预览项")
    func ordersOnlyMatchingItems() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[2].id,
            itemIDs: items.map(\.id)
        ))
        session.preview(relativeTo: items[0].id, placement: .before)
        let replacement = WallpaperItem.fixture(
            url: URL(fileURLWithPath: "/tmp/Wallpapers/replacement.jpg")
        )

        // When
        let orderedItems = session.orderedItems(from: items)
        let missingItems = session.orderedItems(from: Array(items.dropLast()))
        let replacedItems = session.orderedItems(from: [items[0], items[1], replacement])
        let reorderedInput = session.orderedItems(from: [items[1], items[0], items[2]])
        let addedItems = session.orderedItems(from: items + [replacement])

        // Then
        #expect(orderedItems?.map(\.id) == session.previewItemIDs)
        #expect(missingItems == nil)
        #expect(replacedItems == nil)
        #expect(reorderedInput == nil)
        #expect(addedItems == nil)
    }

    @Test("多次预览只保留最终提交目的地")
    func keepsOnlyFinalDestination() throws {
        // Given
        let items = makeItems(names: ["one.jpg", "two.jpg", "three.jpg", "four.jpg"])
        var session = try #require(WallpaperReorderSession(
            sourceID: items[0].id,
            itemIDs: items.map(\.id)
        ))

        // When
        session.preview(relativeTo: items[1].id, placement: .after)
        session.preview(relativeTo: items[3].id, placement: .before)
        session.preview(relativeTo: items[2].id, placement: .after)

        // Then
        #expect(session.destination?.targetID == items[2].id)
        #expect(session.destination?.placement == .after)
        #expect(session.previewItemIDs == [items[1].id, items[2].id, items[0].id, items[3].id])
    }

    @Test("放置判定覆盖上下半区和无高度目标")
    func resolvesDropPlacement() {
        // Given
        let targetHeight: CGFloat = 100

        // When
        let upperPlacement = WallpaperReorderDropDelegate.placement(
            at: CGPoint(x: 0, y: 49),
            targetHeight: targetHeight
        )
        let midpointPlacement = WallpaperReorderDropDelegate.placement(
            at: CGPoint(x: 0, y: 50),
            targetHeight: targetHeight
        )
        let lowerPlacement = WallpaperReorderDropDelegate.placement(
            at: CGPoint(x: 0, y: 51),
            targetHeight: targetHeight
        )
        let missingPlacement = WallpaperReorderDropDelegate.placement(
            at: .zero,
            targetHeight: 0
        )

        // Then
        #expect(upperPlacement == .before)
        #expect(midpointPlacement == .after)
        #expect(lowerPlacement == .after)
        #expect(missingPlacement == nil)
    }

    private func makeItems(names: [String]) -> [WallpaperItem] {
        names.map { name in
            WallpaperItem.fixture(
                url: URL(fileURLWithPath: "/tmp/Wallpapers/\(name)")
            )
        }
    }
}
