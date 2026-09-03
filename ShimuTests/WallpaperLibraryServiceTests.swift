import Foundation
import Testing
@testable import Shimu

@Suite("壁纸图库服务")
@MainActor
struct WallpaperLibraryServiceTests {
    @Test("枚举器只返回第一层支持且可读的普通图片")
    func enumeratesSupportedImagesOnly() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "enumeration")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        try Data([1]).write(to: folderURL.appending(path: "10.jpg"))
        try Data([2]).write(to: folderURL.appending(path: "2.PNG"))
        try Data([3]).write(to: folderURL.appending(path: "notes.txt"))
        try Data([4]).write(to: folderURL.appending(path: ".hidden.jpeg"))
        let nestedFolder = folderURL.appending(path: "Nested", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: nestedFolder, withIntermediateDirectories: true)
        try Data([5]).write(to: nestedFolder.appending(path: "nested.heic"))
        try FileManager.default.createSymbolicLink(
            at: folderURL.appending(path: "linked.jpg"),
            withDestinationURL: folderURL.appending(path: "10.jpg")
        )
        let enumerator = LiveWallpaperFileEnumerator()

        // When
        let items = try await enumerator.items(in: folderURL)

        // Then
        #expect(items.map(\.displayName) == ["2.PNG", "10.jpg"])
        #expect(items.map(\.fileExtension) == ["png", "jpg"])
    }

    @Test("选择文件夹后保存书签并返回已加载状态")
    func selectsFolderAndPersistsBookmark() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let item = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.createdDataToReturn = Data([7, 7])
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([item])
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        let state = await service.selectFolder(at: folderURL)

        // Then
        #expect(state == .loaded(folderName: "Wallpapers", items: [item]))
        #expect(bookmarkStore.savedData == [Data([7, 7])])
        #expect(resourceAccess.startedURLs == [folderURL])
        #expect(resourceAccess.stoppedURLs.isEmpty)
    }

    @Test("恢复 stale 书签时立即重建并保存")
    func refreshesStaleBookmark() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let oldData = Data([1])
        let newData = Data([2])
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        bookmarkStore.dataToLoad = oldData
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.resolvedBookmarkToReturn = .init(url: folderURL, isStale: true)
        bookmarkClient.createdDataToReturn = newData
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([])
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        let state = await service.restoreFolder()

        // Then
        #expect(state == .empty(folderName: "Wallpapers"))
        #expect(bookmarkClient.resolvedData == [oldData])
        #expect(bookmarkStore.savedData == [newData])
    }

    @Test("损坏书签进入权限丢失状态")
    func reportsCorruptedBookmark() async {
        // Given
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        bookmarkStore.dataToLoad = Data([0])
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.resolveErrorToThrow = WallpaperFolderBookmarkError.invalidBookmark
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        let state = await service.restoreFolder()

        // Then
        #expect(state == .permissionLost(folderName: nil))
        #expect(resourceAccess.startedURLs.isEmpty)
    }

    @Test("资源访问失败进入权限丢失状态")
    func reportsScopeFailure() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        bookmarkStore.dataToLoad = Data([1])
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.resolvedBookmarkToReturn = .init(url: folderURL, isStale: false)
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        resourceAccess.startResultToReturn = false
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        let state = await service.restoreFolder()

        // Then
        #expect(state == .permissionLost(folderName: "Wallpapers"))
        #expect(await enumerator.requestedFolderURLs.isEmpty)
    }

    @Test("更换文件夹释放旧 security scope")
    func releasesPreviousFolderScope() async {
        // Given
        let firstURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([])
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        _ = await service.selectFolder(at: firstURL)
        _ = await service.selectFolder(at: secondURL)

        // Then
        #expect(resourceAccess.startedURLs == [firstURL, secondURL])
        #expect(resourceAccess.stoppedURLs == [firstURL])
    }

    @Test("新请求取消仍在枚举的旧请求")
    func cancelsSupersededEnumeration() async {
        // Given
        let firstURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: firstURL.appending(path: "first.jpg"))
        let secondItem = WallpaperItem.fixture(url: secondURL.appending(path: "second.jpg"))
        let gate = AsyncGate()
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setHandler { folderURL in
            if folderURL == firstURL {
                await gate.wait()
                try Task.checkCancellation()
                return [firstItem]
            }
            return [secondItem]
        }
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            enumerator: enumerator,
            orderStore: WallpaperOrderStoringSpyingStub()
        )

        // When
        let firstTask = Task { @MainActor in
            await service.selectFolder(at: firstURL)
        }
        await gate.waitUntilOccupied()
        let secondState = await service.selectFolder(at: secondURL)
        await gate.open()
        let firstState = await firstTask.value

        // Then
        #expect(secondState == .loaded(folderName: "Second", items: [secondItem]))
        #expect(firstState == .loading)
        #expect(await enumerator.cancellationCount == 1)
    }

    @Test("没有自定义顺序时保留枚举器顺序且不写入")
    func preservesEnumeratorOrderWithoutSavedOrder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        let service = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let state = await service.selectFolder(at: folderURL)

        // Then
        #expect(state == .loaded(folderName: "Wallpapers", items: [firstItem, secondItem]))
        #expect(orderStore.saveCalls.isEmpty)
    }

    @Test("恢复和选择文件夹时都应用已保存顺序")
    func appliesSavedOrderWhenRestoringAndSelecting() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[folderURL.standardizedFileURL.path] = ["two.jpg", "one.jpg"]

        let restoreBookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        restoreBookmarkStore.dataToLoad = Data([1])
        let restoreBookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        restoreBookmarkClient.resolvedBookmarkToReturn = .init(url: folderURL, isStale: false)
        let restoreEnumerator = WallpaperFileEnumeratingSpyingStub()
        await restoreEnumerator.setItemsToReturn([firstItem, secondItem])
        let restoreService = WallpaperLibraryService(
            bookmarkStore: restoreBookmarkStore,
            bookmarkClient: restoreBookmarkClient,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: restoreEnumerator,
            orderStore: orderStore
        )

        let selectEnumerator = WallpaperFileEnumeratingSpyingStub()
        await selectEnumerator.setItemsToReturn([firstItem, secondItem])
        let selectService = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: selectEnumerator,
            orderStore: orderStore
        )

        // When
        let restoredState = await restoreService.restoreFolder()
        let selectedState = await selectService.selectFolder(at: folderURL)

        // Then
        let expectedState = WallpaperLibraryState.loaded(
            folderName: "Wallpapers",
            items: [secondItem, firstItem]
        )
        #expect(restoredState == expectedState)
        #expect(selectedState == expectedState)
    }

    @Test("新图片按枚举器顺序追加到自定义顺序末尾")
    func appendsNewItemsInEnumeratorOrder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem, thirdItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[folderURL.standardizedFileURL.path] = ["two.jpg"]
        let service = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let state = await service.selectFolder(at: folderURL)

        // Then
        #expect(state == .loaded(
            folderName: "Wallpapers",
            items: [secondItem, firstItem, thirdItem]
        ))
        #expect(orderStore.saveCalls.last?.fileNames == ["two.jpg", "one.jpg", "three.jpg"])
    }

    @Test("重复恢复新增图片时保留自定义顺序并追加新图片")
    func repeatedRestoreAppendsNewItemsAfterSavedOrder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        bookmarkStore.dataToLoad = Data([1])
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.resolvedBookmarkToReturn = .init(url: folderURL, isStale: false)
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[folderURL.standardizedFileURL.path] = [
            "two.jpg", "one.jpg",
        ]
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let initialState = await service.restoreFolder()
        await enumerator.setItemsToReturn([firstItem, secondItem, thirdItem])
        let refreshedState = await service.restoreFolder()

        // Then
        #expect(initialState == .loaded(
            folderName: "Wallpapers",
            items: [secondItem, firstItem]
        ))
        #expect(refreshedState == .loaded(
            folderName: "Wallpapers",
            items: [secondItem, firstItem, thirdItem]
        ))
        #expect(orderStore.saveCalls.last?.fileNames == ["two.jpg", "one.jpg", "three.jpg"])
    }

    @Test("重复恢复删除图片时保留剩余顺序并清理顺序键")
    func repeatedRestoreRemovesMissingItemsFromSavedOrder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let bookmarkStore = WallpaperFolderBookmarkStoringSpyingStub()
        bookmarkStore.dataToLoad = Data([1])
        let bookmarkClient = WallpaperFolderBookmarkingSpyingStub()
        bookmarkClient.resolvedBookmarkToReturn = .init(url: folderURL, isStale: false)
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem, thirdItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[folderURL.standardizedFileURL.path] = [
            "three.jpg", "one.jpg", "two.jpg",
        ]
        let service = WallpaperLibraryService(
            bookmarkStore: bookmarkStore,
            bookmarkClient: bookmarkClient,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let initialState = await service.restoreFolder()
        await enumerator.setItemsToReturn([secondItem, thirdItem])
        let refreshedState = await service.restoreFolder()

        // Then
        #expect(initialState == .loaded(
            folderName: "Wallpapers",
            items: [thirdItem, firstItem, secondItem]
        ))
        #expect(refreshedState == .loaded(
            folderName: "Wallpapers",
            items: [thirdItem, secondItem]
        ))
        #expect(orderStore.saveCalls.last?.fileNames == ["three.jpg", "two.jpg"])
    }

    @Test("失效和重复顺序键会被清理并回写")
    func cleansInvalidSavedOrder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[folderURL.standardizedFileURL.path] = [
            "missing.jpg", "two.jpg", "two.jpg", "one.jpg",
        ]
        let service = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let state = await service.selectFolder(at: folderURL)

        // Then
        #expect(state == .loaded(folderName: "Wallpapers", items: [secondItem, firstItem]))
        #expect(orderStore.saveCalls.last?.fileNames == ["two.jpg", "one.jpg"])
    }

    @Test("不同文件夹读取各自的自定义顺序")
    func isolatesSavedOrderByFolder() async {
        // Given
        let firstFolderURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondFolderURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        let firstA = WallpaperItem.fixture(url: firstFolderURL.appending(path: "a.jpg"))
        let firstB = WallpaperItem.fixture(url: firstFolderURL.appending(path: "b.jpg"))
        let secondA = WallpaperItem.fixture(url: secondFolderURL.appending(path: "a.jpg"))
        let secondB = WallpaperItem.fixture(url: secondFolderURL.appending(path: "b.jpg"))
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setHandler { folderURL in
            folderURL == firstFolderURL ? [firstA, firstB] : [secondA, secondB]
        }
        let orderStore = WallpaperOrderStoringSpyingStub()
        orderStore.ordersByFolderPath[firstFolderURL.standardizedFileURL.path] = ["b.jpg", "a.jpg"]
        orderStore.ordersByFolderPath[secondFolderURL.standardizedFileURL.path] = ["a.jpg", "b.jpg"]
        let service = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )

        // When
        let firstState = await service.selectFolder(at: firstFolderURL)
        let secondState = await service.selectFolder(at: secondFolderURL)

        // Then
        #expect(firstState == .loaded(folderName: "First", items: [firstB, firstA]))
        #expect(secondState == .loaded(folderName: "Second", items: [secondA, secondB]))
    }

    @Test("只保存活动文件夹的完整顺序")
    func persistsOnlyCompleteOrderForActiveFolder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let otherFolderURL = URL(fileURLWithPath: "/tmp/Other", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let foreignItem = WallpaperItem.fixture(url: otherFolderURL.appending(path: "foreign.jpg"))
        let enumerator = WallpaperFileEnumeratingSpyingStub()
        await enumerator.setItemsToReturn([firstItem, secondItem])
        let orderStore = WallpaperOrderStoringSpyingStub()
        let service = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: enumerator,
            orderStore: orderStore
        )
        let inactiveService = WallpaperLibraryService(
            bookmarkStore: WallpaperFolderBookmarkStoringSpyingStub(),
            bookmarkClient: WallpaperFolderBookmarkingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            enumerator: WallpaperFileEnumeratingSpyingStub(),
            orderStore: orderStore
        )
        _ = await service.selectFolder(at: folderURL)

        // When
        service.persistOrder([secondItem, firstItem])
        service.persistOrder([firstItem])
        service.persistOrder([firstItem, foreignItem])
        inactiveService.persistOrder([firstItem, secondItem])

        // Then
        #expect(orderStore.saveCalls == [
            .init(fileNames: ["two.jpg", "one.jpg"], folderURL: folderURL),
        ])
    }

    private func makeTemporaryDirectory(named name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "Shimu-\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
