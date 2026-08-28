import Foundation
import Testing
@testable import Shimu

@Suite("壁纸图库性能契约")
struct WallpaperLibraryPerformanceTests {
    @Test("一千个虚拟壁纸保持稳定唯一身份", .timeLimit(.minutes(1)))
    func buildsThousandItemModel() {
        // Given
        let items = (0..<1_000).map { index in
            WallpaperItem.fixture(
                url: URL(fileURLWithPath: "/tmp/wallpaper-\(index).jpg"),
                modificationDate: Date(timeIntervalSinceReferenceDate: Double(index))
            )
        }

        // When
        let state = WallpaperLibraryState.loaded(folderName: "性能测试", items: items)

        // Then
        #expect(items.count == 1_000)
        #expect(Set(items.map(\.id)).count == 1_000)
        #expect(state == .loaded(folderName: "性能测试", items: items))
    }

    @Test("缩略图缓存有固定数量和成本上限")
    func enforcesThumbnailCacheLimits() async {
        // Given
        let service = WallpaperThumbnailService()

        // Then
        #expect(await service.cacheCountLimit == 160)
        #expect(await service.cacheCostLimit == 100_663_296)
    }

    @Test("已取消任务不会开始图片解码")
    func cancelledTaskDoesNotDecode() async {
        // Given
        let service = WallpaperThumbnailService()
        let item = WallpaperItem.fixture(
            url: URL(fileURLWithPath: "/tmp/cancelled.jpg")
        )

        // When
        let task = Task {
            withUnsafeCurrentTask { currentTask in
                currentTask?.cancel()
            }
            return await service.thumbnail(for: item, maxPixelSize: 400)
        }
        let image = await task.value

        // Then
        #expect(image == nil)
        #expect(await service.decodeCount == 0)
    }
}
