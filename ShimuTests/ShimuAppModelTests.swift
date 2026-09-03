import Foundation
import Testing
@testable import Shimu

@Suite("时幕根状态")
@MainActor
struct ShimuAppModelTests {
    @Test("成功应用后保存选择并配对资源访问")
    func recordsSuccessfulApplication() async {
        // Given
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.resultToReturn = .success
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let model = ShimuAppModel(wallpaperApplier: applier, resourceAccess: resourceAccess)

        // When
        await model.applyWallpaper(at: targetURL)

        // Then
        #expect(model.selectedWallpaperURL == targetURL)
        #expect(model.isApplyingWallpaper == false)
        #expect(model.presentedError == nil)
        #expect(resourceAccess.startedURLs == [targetURL])
        #expect(resourceAccess.stoppedURLs == [targetURL])
    }

    @Test("资源授权失败时不调用壁纸服务")
    func rejectsUnavailableResourceAccess() async {
        // Given
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let applier = DesktopWallpaperApplyingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        resourceAccess.startResultToReturn = false
        let model = ShimuAppModel(wallpaperApplier: applier, resourceAccess: resourceAccess)

        // When
        await model.applyWallpaper(at: targetURL)

        // Then
        #expect(applier.applyCalls.isEmpty)
        #expect(resourceAccess.stoppedURLs.isEmpty)
        #expect(model.presentedError == .fileAccessDenied)
        #expect(model.isApplyingWallpaper == false)
    }

    @Test("可读子文件继承文件夹授权时无需独立资源作用域")
    func appliesReachableFileWhenDirectScopeIsUnavailable() async throws {
        // Given
        let targetURL = FileManager.default.temporaryDirectory
            .appending(path: "Shimu-reachable-\(UUID().uuidString).jpg")
        try Data([1]).write(to: targetURL)
        defer { try? FileManager.default.removeItem(at: targetURL) }

        let applier = DesktopWallpaperApplyingSpyingStub()
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        resourceAccess.startResultToReturn = false
        let model = ShimuAppModel(wallpaperApplier: applier, resourceAccess: resourceAccess)

        // When
        await model.applyWallpaper(at: targetURL)

        // Then
        #expect(applier.applyCalls == [targetURL])
        #expect(model.selectedWallpaperURL == targetURL)
        #expect(model.presentedError == nil)
        #expect(resourceAccess.stoppedURLs.isEmpty)
    }

    @Test("服务失败时产生可展示错误并保留上次选择")
    func presentsServiceFailure() async {
        // Given
        let previousURL = URL(fileURLWithPath: "/tmp/previous.jpg")
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.resultToReturn = .noScreens
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: resourceAccess,
            selectedWallpaperURL: previousURL
        )

        // When
        await model.applyWallpaper(at: targetURL)

        // Then
        #expect(model.selectedWallpaperURL == previousURL)
        #expect(model.presentedError == .noScreens)
        #expect(resourceAccess.stoppedURLs == [targetURL])
    }

    @Test("同步书签准备失败时保留上次选择并结束资源访问")
    func presentsSynchronizationPreparationFailure() async {
        // Given
        let previousURL = URL(fileURLWithPath: "/tmp/previous.jpg")
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.resultToReturn = .synchronizationPreparationFailed
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: resourceAccess,
            selectedWallpaperURL: previousURL
        )

        // When
        await model.applyWallpaper(at: targetURL)

        // Then
        #expect(model.selectedWallpaperURL == previousURL)
        #expect(model.presentedError == .synchronizationPreparationFailed)
        #expect(resourceAccess.startedURLs == [targetURL])
        #expect(resourceAccess.stoppedURLs == [targetURL])
    }

    @Test("快速连续选择时合并为最后一次写操作")
    func coalescesConcurrentApplicationToLatestSelection() async {
        // Given
        let firstURL = URL(fileURLWithPath: "/tmp/first.jpg")
        let secondURL = URL(fileURLWithPath: "/tmp/second.jpg")
        let gate = AsyncGate()
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let model = ShimuAppModel(wallpaperApplier: applier, resourceAccess: resourceAccess)

        // When
        let firstTask = Task { @MainActor in
            await model.applyWallpaper(at: firstURL)
        }
        await gate.waitUntilOccupied()
        await model.applyWallpaper(at: secondURL)

        await gate.open()
        await firstTask.value

        // Then
        #expect(applier.applyCalls == [firstURL, secondURL])
        #expect(resourceAccess.startedURLs == [firstURL, secondURL])
        #expect(resourceAccess.stoppedURLs == [firstURL, secondURL])
        #expect(model.selectedWallpaperURL == secondURL)
        #expect(model.isApplyingWallpaper == false)
    }

    @Test("取消文件选择不显示错误")
    func ignoresFileSelectionCancellation() {
        // Given
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub()
        )

        // When
        model.presentFileSelectionError(for: CocoaError(.userCancelled))

        // Then
        #expect(model.presentedError == nil)
    }

    @Test("真实文件选择失败显示错误")
    func presentsFileSelectionFailure() {
        // Given
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub()
        )

        // When
        model.presentFileSelectionError(for: CocoaError(.fileReadUnknown))

        // Then
        #expect(model.presentedError == .fileSelectionFailed)
    }

    @Test("图库只在首次出现时恢复一次")
    func restoresWallpaperLibraryOnce() async {
        // Given
        let item = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/one.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )

        // When
        await model.restoreWallpaperLibraryIfNeeded()
        await model.restoreWallpaperLibraryIfNeeded()

        // Then
        #expect(library.restoreCallCount == 1)
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Wallpapers", items: [item]))
    }

    @Test("旧文件夹结果不会覆盖较新的选择")
    func ignoresSupersededLibraryResult() async {
        // Given
        let firstURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: firstURL.appending(path: "first.jpg"))
        let secondItem = WallpaperItem.fixture(url: secondURL.appending(path: "second.jpg"))
        let gate = AsyncGate()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.selectHandler = { folderURL in
            if folderURL == firstURL {
                await gate.wait()
                return .loaded(folderName: "First", items: [firstItem])
            }
            return .loaded(folderName: "Second", items: [secondItem])
        }
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )

        // When
        let firstTask = Task { @MainActor in
            await model.selectWallpaperFolder(at: firstURL)
        }
        await gate.waitUntilOccupied()
        await model.selectWallpaperFolder(at: secondURL)
        await gate.open()
        await firstTask.value

        // Then
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Second", items: [secondItem]))
    }

    @Test("已加载文件夹可以手动刷新并采用最新结果")
    func refreshesLoadedWallpaperLibrary() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.selectResultToReturn = .loaded(folderName: "Wallpapers", items: [firstItem])
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.selectWallpaperFolder(at: folderURL)
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        )

        // When
        await model.refreshWallpaperLibrary()

        // Then
        #expect(library.restoreCallCount == 1)
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        ))
        #expect(model.canRefreshWallpaperLibrary)
    }

    @Test("无文件夹和不可恢复错误不会发起刷新")
    func rejectsRefreshWithoutRecoverableFolder() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let library = WallpaperLibraryLoadingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )

        // When
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.wallpaperLibraryState == .noFolder)
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 0)

        // When
        library.selectResultToReturn = .failed(.bookmarkCreationFailed)
        await model.selectWallpaperFolder(at: folderURL)
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.wallpaperLibraryState == .failed(.bookmarkCreationFailed))
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 0)

        // When
        library.selectResultToReturn = .permissionLost(folderName: "Wallpapers")
        await model.selectWallpaperFolder(at: folderURL)
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.wallpaperLibraryState == .permissionLost(folderName: "Wallpapers"))
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 0)

        // When
        library.selectResultToReturn = .failed(.serviceUnavailable)
        await model.selectWallpaperFolder(at: folderURL)
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.wallpaperLibraryState == .failed(.serviceUnavailable))
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 0)
    }

    @Test("空文件夹和枚举失败状态允许重试刷新")
    func refreshesRecoverableWallpaperLibraryStates() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let recoverableStates: [WallpaperLibraryState] = [
            .empty(folderName: "Wallpapers"),
            .failed(.enumerationFailed),
        ]

        for recoverableState in recoverableStates {
            let library = WallpaperLibraryLoadingSpyingStub()
            library.selectResultToReturn = recoverableState
            library.restoreResultToReturn = .empty(folderName: "Wallpapers")
            let model = ShimuAppModel(
                wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
                resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
                wallpaperLibrary: library
            )
            await model.selectWallpaperFolder(at: folderURL)

            // When
            let canRefresh = model.canRefreshWallpaperLibrary
            await model.refreshWallpaperLibrary()

            // Then
            #expect(canRefresh)
            #expect(library.restoreCallCount == 1)
            #expect(model.wallpaperLibraryState == .empty(folderName: "Wallpapers"))
        }
    }

    @Test("慢刷新结果不会覆盖较新的文件夹选择")
    func ignoresRefreshResultSupersededByFolderSelection() async {
        // Given
        let firstURL = URL(fileURLWithPath: "/tmp/First", isDirectory: true)
        let secondURL = URL(fileURLWithPath: "/tmp/Second", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: firstURL.appending(path: "first.jpg"))
        let secondItem = WallpaperItem.fixture(url: secondURL.appending(path: "second.jpg"))
        let gate = AsyncGate()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.selectResultToReturn = .loaded(folderName: "First", items: [firstItem])
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.selectWallpaperFolder(at: firstURL)
        library.restoreHandler = {
            await gate.wait()
            return .loaded(folderName: "First", items: [firstItem])
        }

        // When
        let refreshTask = Task { @MainActor in
            await model.refreshWallpaperLibrary()
        }
        await gate.waitUntilOccupied()
        library.selectResultToReturn = .loaded(folderName: "Second", items: [secondItem])
        await model.selectWallpaperFolder(at: secondURL)
        await gate.open()
        await refreshTask.value

        // Then
        #expect(library.restoreCallCount == 1)
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Second", items: [secondItem]))
    }

    @Test("刷新期间使用加载状态阻止重复刷新")
    func preventsDuplicateRefreshWhileLoading() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let item = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let gate = AsyncGate()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.selectResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.selectWallpaperFolder(at: folderURL)
        library.restoreHandler = {
            await gate.wait()
            return .loaded(folderName: "Wallpapers", items: [item])
        }

        // When
        let refreshTask = Task { @MainActor in
            await model.refreshWallpaperLibrary()
        }
        await gate.waitUntilOccupied()
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.wallpaperLibraryState == .loading)
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 1)

        await gate.open()
        await refreshTask.value
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Wallpapers", items: [item]))
    }

    @Test("系统写操作进行中不允许刷新壁纸文件夹")
    func rejectsWallpaperRefreshDuringSystemWrite() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let item = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let applyGate = AsyncGate()
        let library = WallpaperLibraryLoadingSpyingStub()
        library.selectResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.applyHandler = { _ in
            await applyGate.wait()
            return .success
        }
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.selectWallpaperFolder(at: folderURL)
        let applyTask = Task { @MainActor in
            await model.applyWallpaper(at: folderURL.appending(path: "active.jpg"))
        }
        await applyGate.waitUntilOccupied()

        // When
        await model.refreshWallpaperLibrary()

        // Then
        #expect(model.canRefreshWallpaperLibrary == false)
        #expect(library.restoreCallCount == 0)
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Wallpapers", items: [item]))

        await applyGate.open()
        await applyTask.value
    }

    @Test("将末项移动到首项之前并保存完整顺序")
    func movesLastWallpaperBeforeFirst() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem, thirdItem]
        )
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.restoreWallpaperLibraryIfNeeded()

        // When
        model.moveWallpaper(id: thirdItem.id, relativeTo: firstItem.id, placement: .before)

        // Then
        let expectedItems = [thirdItem, firstItem, secondItem]
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: expectedItems
        ))
        #expect(library.persistedOrders == [expectedItems])
        #expect(expectedItems.map(\.id) == [thirdItem.id, firstItem.id, secondItem.id])
    }

    @Test("将首项移动到末项之后并保持当前壁纸")
    func movesFirstWallpaperAfterLastWithoutApplying() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem, thirdItem]
        )
        let applier = DesktopWallpaperApplyingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library,
            selectedWallpaperURL: firstItem.url
        )
        await model.restoreWallpaperLibraryIfNeeded()

        // When
        model.moveWallpaper(id: firstItem.id, relativeTo: thirdItem.id, placement: .after)

        // Then
        let expectedItems = [secondItem, thirdItem, firstItem]
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: expectedItems
        ))
        #expect(model.selectedWallpaperURL == firstItem.url)
        #expect(applier.applyCalls.isEmpty)
        #expect(library.persistedOrders == [expectedItems])
    }

    @Test("相邻壁纸可以前移再后移")
    func movesAdjacentWallpapersInBothDirections() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem, thirdItem]
        )
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.restoreWallpaperLibraryIfNeeded()

        // When
        model.moveWallpaper(id: secondItem.id, relativeTo: firstItem.id, placement: .before)
        model.moveWallpaper(id: secondItem.id, relativeTo: firstItem.id, placement: .after)

        // Then
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem, thirdItem]
        ))
        #expect(library.persistedOrders == [
            [secondItem, firstItem, thirdItem],
            [firstItem, secondItem, thirdItem],
        ])
    }

    @Test("无效来源目标和非加载状态不会改变顺序")
    func ignoresInvalidWallpaperMoves() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let missingID = folderURL.appending(path: "missing.jpg")
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        )
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.restoreWallpaperLibraryIfNeeded()
        let unloadedModel = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: WallpaperLibraryLoadingSpyingStub()
        )

        // When
        model.moveWallpaper(id: firstItem.id, relativeTo: firstItem.id, placement: .after)
        model.moveWallpaper(id: missingID, relativeTo: firstItem.id, placement: .before)
        model.moveWallpaper(id: firstItem.id, relativeTo: missingID, placement: .after)
        unloadedModel.moveWallpaper(id: firstItem.id, relativeTo: secondItem.id, placement: .before)

        // Then
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        ))
        #expect(library.persistedOrders.isEmpty)
        #expect(unloadedModel.wallpaperLibraryState == .noFolder)
    }

    @Test("系统写操作进行中拒绝重排壁纸")
    func rejectsWallpaperMoveDuringSystemWrite() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        )
        let gate = AsyncGate()
        let applier = DesktopWallpaperApplyingSpyingStub()
        applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.restoreWallpaperLibraryIfNeeded()
        let applyTask = Task { @MainActor in
            await model.applyWallpaper(at: folderURL.appending(path: "active.jpg"))
        }
        await gate.waitUntilOccupied()

        // When
        model.moveWallpaper(id: secondItem.id, relativeTo: firstItem.id, placement: .before)

        // Then
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem]
        ))
        #expect(library.persistedOrders.isEmpty)

        await gate.open()
        await applyTask.value
    }

    @Test("连续非相邻重排不会重复或丢失壁纸")
    func preservesItemsAcrossConsecutiveNonAdjacentMoves() async {
        // Given
        let folderURL = URL(fileURLWithPath: "/tmp/Wallpapers", isDirectory: true)
        let firstItem = WallpaperItem.fixture(url: folderURL.appending(path: "one.jpg"))
        let secondItem = WallpaperItem.fixture(url: folderURL.appending(path: "two.jpg"))
        let thirdItem = WallpaperItem.fixture(url: folderURL.appending(path: "three.jpg"))
        let fourthItem = WallpaperItem.fixture(url: folderURL.appending(path: "four.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(
            folderName: "Wallpapers",
            items: [firstItem, secondItem, thirdItem, fourthItem]
        )
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        await model.restoreWallpaperLibraryIfNeeded()

        // When
        model.moveWallpaper(id: fourthItem.id, relativeTo: secondItem.id, placement: .before)
        model.moveWallpaper(id: firstItem.id, relativeTo: thirdItem.id, placement: .after)
        model.moveWallpaper(id: secondItem.id, relativeTo: firstItem.id, placement: .after)

        // Then
        let expectedItems = [fourthItem, thirdItem, firstItem, secondItem]
        #expect(model.wallpaperLibraryState == .loaded(
            folderName: "Wallpapers",
            items: expectedItems
        ))
        #expect(Set(expectedItems.map(\.id)).count == expectedItems.count)
        #expect(library.persistedOrders.count == 3)
        #expect(library.persistedOrders.last == expectedItems)
    }

    @Test("首次切换先显示权限说明且不执行脚本")
    func explainsAutomationBeforeFirstChange() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = false
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )

        // When
        await model.requestAppearanceChange(.dark)

        // Then
        #expect(model.isShowingAppearancePermissionExplanation)
        #expect(model.pendingAppearanceMode == .dark)
        #expect(appearance.setModeCalls.isEmpty)
    }

    @Test("首次启动也读取当前系统外观")
    func refreshesAppearanceBeforeAutomationExplanation() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .dark
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = false
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )

        // When
        await model.refreshSystemAppearance()

        // Then
        #expect(model.systemAppearanceMode == .dark)
        #expect(appearance.currentModeCallCount == 1)
        #expect(explanationStore.hasExplained == false)
        #expect(appearance.setModeCalls.isEmpty)
    }

    @Test("取消权限说明不会执行脚本")
    func cancelsAutomationExplanation() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )
        await model.requestAppearanceChange(.dark)

        // When
        model.cancelAppearanceAutomationExplanation()

        // Then
        #expect(model.isShowingAppearancePermissionExplanation == false)
        #expect(model.pendingAppearanceMode == nil)
        #expect(appearance.setModeCalls.isEmpty)
    }

    @Test("确认说明后只执行一次目标切换并宣布结果")
    func confirmsAutomationAndChangesMode() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        let announcer = AppearanceChangeAnnouncingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            appearanceAnnouncer: announcer
        )
        await model.requestAppearanceChange(.dark)

        // When
        await model.confirmAppearanceAutomationExplanation()

        // Then
        #expect(explanationStore.hasExplained)
        #expect(appearance.setModeCalls == [.dark])
        #expect(model.systemAppearanceMode == .dark)
        #expect(announcer.announcedModes == [.dark])
    }

    @Test("权限错误保留当前模式且不影响图库")
    func keepsWallpaperStateAfterAppearancePermissionFailure() async {
        // Given
        let item = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/one.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .light
        appearance.setModeErrorToThrow = .permissionDenied
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = true
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library,
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )
        await model.restoreWallpaperLibraryIfNeeded()
        await model.refreshSystemAppearance()

        // When
        await model.requestAppearanceChange(.dark)

        // Then
        #expect(model.systemAppearanceMode == .light)
        #expect(model.appearanceError == .permissionDenied)
        #expect(model.wallpaperLibraryState == .loaded(folderName: "Wallpapers", items: [item]))
    }

    @Test("相同外观不会重复写入")
    func skipsRedundantAppearanceWrite() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .dark
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = true
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )
        await model.refreshSystemAppearance()

        // When
        await model.requestAppearanceChange(.dark)

        // Then
        #expect(appearance.setModeCalls.isEmpty)
        #expect(model.systemAppearanceMode == .dark)
    }

    @Test("重试会重新执行刚才失败的目标模式")
    func retriesFailedAppearanceTarget() async {
        // Given
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.setModeErrorToThrow = .executionFailed
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = true
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore
        )
        await model.requestAppearanceChange(.dark)
        appearance.setModeErrorToThrow = nil

        // When
        await model.retryAppearanceChange()

        // Then
        #expect(appearance.setModeCalls == [.dark, .dark])
        #expect(model.systemAppearanceMode == .dark)
        #expect(model.appearanceError == nil)
        #expect(model.failedAppearanceMode == nil)
    }

    @Test("新建组合创建独立书签并原子保存")
    func createsDesktopScene() async throws {
        // Given
        let store = DesktopSceneStoringSpyingStub()
        let bookmarker = DesktopSceneBookmarkingSpyingStub()
        bookmarker.createdDataToReturn = Data([8, 8])
        let fixedNow = Date(timeIntervalSinceReferenceDate: 100)
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            desktopSceneStore: store,
            desktopSceneBookmarker: bookmarker,
            now: { fixedNow }
        )
        let item = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/night.jpg"))
        model.beginCreatingDesktopScene(from: item)
        var draft = try #require(model.desktopSceneDraft)
        draft.name = "  夜晚  "
        draft.appearance = .dark

        // When
        let didSave = await model.saveDesktopSceneDraft(draft)

        // Then
        #expect(didSave)
        let scene = try #require(model.desktopScenes.first)
        #expect(scene.name == "夜晚")
        #expect(scene.wallpaperBookmark == Data([8, 8]))
        #expect(scene.appearance == .dark)
        #expect(scene.createdAt == fixedNow)
        #expect(bookmarker.createdURLs == [item.url])
        #expect(await store.savedBatches.last == [scene])
    }

    @Test("编辑后可按稳定 ID 删除同一组合")
    func editsAndDeletesDesktopScene() async throws {
        // Given
        let original = DesktopScene.fixture(name: "工作")
        let store = DesktopSceneStoringSpyingStub()
        await store.configureLoad(scenes: [original])
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            desktopSceneStore: store,
            desktopSceneBookmarker: DesktopSceneBookmarkingSpyingStub(),
            now: { Date(timeIntervalSinceReferenceDate: 200) }
        )
        await model.loadDesktopScenesIfNeeded()
        model.beginEditingDesktopScene(original)
        var draft = try #require(model.desktopSceneDraft)
        draft.name = "专注"

        // When
        #expect(await model.saveDesktopSceneDraft(draft))
        let edited = try #require(model.desktopScenes.first)
        model.requestDesktopSceneDeletion(edited)
        await model.deleteDesktopScene(edited)

        // Then
        #expect(edited.id == original.id)
        #expect(edited.name == "专注")
        #expect(model.desktopScenes.isEmpty)
        #expect(model.scenePendingDeletion == nil)
    }

    @Test("系统应用成功但元数据保存失败时不回滚系统结果")
    func preservesSystemSuccessWhenMetadataSaveFails() async {
        // Given
        let scene = DesktopScene.fixture(name: "夜晚", appearance: .dark)
        let store = DesktopSceneStoringSpyingStub()
        await store.configureLoad(scenes: [scene])
        let applier = DesktopSceneApplyingSpyingStub()
        applier.outcomeToReturn = DesktopSceneApplyOutcome(
            result: .success,
            resolvedWallpaperURL: URL(fileURLWithPath: "/tmp/night.jpg"),
            refreshedBookmark: Data([9])
        )
        let fixedNow = Date(timeIntervalSinceReferenceDate: 300)
        let model = ShimuAppModel(
            wallpaperApplier: DesktopWallpaperApplyingSpyingStub(),
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            desktopSceneStore: store,
            desktopSceneBookmarker: DesktopSceneBookmarkingSpyingStub(),
            desktopSceneApplier: applier,
            now: { fixedNow }
        )
        await model.loadDesktopScenesIfNeeded()
        await store.configureSave(error: .writeFailed)

        // When
        await model.applyDesktopScene(scene)

        // Then
        #expect(model.selectedWallpaperURL == URL(fileURLWithPath: "/tmp/night.jpg"))
        #expect(model.systemAppearanceMode == .dark)
        #expect(model.desktopScenes.first?.lastUsedAt == fixedNow)
        #expect(model.desktopSceneStatus == .appliedMetadataSaveFailed(name: "夜晚"))
    }

    @Test("组合应用期间拒绝其他系统写操作")
    func rejectsCompetingWritesDuringSceneApplication() async {
        // Given
        let scene = DesktopScene.fixture()
        let gate = AsyncGate()
        let sceneApplier = DesktopSceneApplyingSpyingStub()
        sceneApplier.applyHandler = { _ in
            await gate.wait()
            return DesktopSceneApplyOutcome(
                result: .success,
                resolvedWallpaperURL: URL(fileURLWithPath: "/tmp/scene.jpg"),
                refreshedBookmark: nil
            )
        }
        let wallpaperApplier = DesktopWallpaperApplyingSpyingStub()
        let appearance = SystemAppearanceServicingSpyingStub()
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = true
        let model = ShimuAppModel(
            wallpaperApplier: wallpaperApplier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            desktopSceneStore: DesktopSceneStoringSpyingStub(),
            desktopSceneBookmarker: DesktopSceneBookmarkingSpyingStub(),
            desktopSceneApplier: sceneApplier
        )

        // When
        let sceneTask = Task { @MainActor in
            await model.applyDesktopScene(scene)
        }
        await gate.waitUntilOccupied()
        await model.applyDesktopScene(.fixture(name: "第二个"))
        await model.applyWallpaper(at: URL(fileURLWithPath: "/tmp/other.jpg"))
        await model.requestAppearanceChange(.dark)

        // Then
        #expect(sceneApplier.appliedScenes == [scene])
        #expect(wallpaperApplier.applyCalls.isEmpty)
        #expect(appearance.setModeCalls.isEmpty)

        await gate.open()
        await sceneTask.value
        #expect(model.isApplyingScene == false)
    }
}
