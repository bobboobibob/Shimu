import Foundation
import Testing
@testable import Shimu

@Suite("时幕根状态")
@MainActor
struct ShimuAppModelTests {
    @Test("主动切换外观立即应用绑定壁纸")
    func appliesBoundWallpaperAfterManualAppearanceChange() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.requestAppearanceChange(.dark)

        // Then
        #expect(context.appearance.setModeCalls == [.dark])
        #expect(context.applier.applyCalls == [context.item.url])
        #expect(context.model.selectedWallpaperURL == context.item.url)
    }

    @Test("主动切换外观没有绑定时只切外观")
    func changesOnlyAppearanceWithoutBinding() async {
        // Given
        let context = followTestContext()
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.requestAppearanceChange(.dark)

        // Then
        #expect(context.model.systemAppearanceMode == .dark)
        #expect(context.applier.applyCalls.isEmpty)
    }

    @Test("主动切换外观失败时不应用壁纸")
    func skipsWallpaperWhenAppearanceWriteFails() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        context.appearance.setModeErrorToThrow = .permissionDenied
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.requestAppearanceChange(.dark)

        // Then
        #expect(context.applier.applyCalls.isEmpty)
        #expect(context.model.appearanceError == .permissionDenied)
        #expect(context.model.failedAppearanceMode == .dark)
    }

    @Test("主动切换后的壁纸写入失败时提示一次")
    func presentsManualAppearanceWallpaperFailure() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .synchronizationPreparationFailed
        }
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        let change = Task { await context.model.requestAppearanceChange(.dark) }
        await gate.waitUntilOccupied()
        context.observer.simulateChange(to: .dark)
        await gate.open()
        await change.value
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.item.url])
        #expect(context.model.isPresentingError)
        #expect(context.model.presentedError == .synchronizationPreparationFailed)
        #expect(context.model.automaticFollowFailure == nil)
    }

    @Test("系统变为深色时应用对应壁纸")
    func followsDarkAppearance() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.item.url])
        #expect(context.model.selectedWallpaperURL == context.item.url)
    }

    @Test("没有对应绑定时不更换壁纸")
    func ignoresAppearanceWithoutBinding() async {
        // Given
        let context = followTestContext()

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
    }

    @Test("绑定文件已移走时不更换壁纸")
    func ignoresMissingBoundWallpaper() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["missing.jpg"]))

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
        #expect(context.model.appearanceBindings.fileNames(for: .dark) == ["missing.jpg"])
    }

    @Test("当前壁纸已匹配时不重复写入")
    func skipsAlreadySelectedBoundWallpaper() async {
        // Given
        let context = followTestContext(
            binding: .fixture(darkFileNames: ["follow.jpg"]),
            alreadySelected: true
        )

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
    }

    @Test("关闭自动跟随后仍读取外观但不更换壁纸")
    func honorsAppearanceFollowPreference() async {
        // Given
        let context = followTestContext(
            binding: .fixture(darkFileNames: ["follow.jpg"]),
            isEnabled: false
        )

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
        #expect(context.model.systemAppearanceMode == .dark)
    }

    @Test("无图库时静默跳过")
    func ignoresFollowWithoutLibrary() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        context.library.restoreResultToReturn = .noFolder

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
        #expect(context.model.automaticFollowFailure == nil)
        #expect(context.model.presentedError == nil)
    }

    @Test("后台换壁纸失败不弹出错误")
    func keepsAutomaticFollowFailureOutOfAlert() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        context.applier.resultToReturn = .synchronizationPreparationFailed

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.model.automaticFollowFailure == .synchronizationPreparationFailed)
        #expect(context.model.isPresentingError == false)
    }

    @Test("收到系统外观变化时同步界面状态")
    func updatesObservedSystemAppearance() async {
        // Given
        let context = followTestContext()
        await context.model.refreshSystemAppearance()

        // When
        context.observer.simulateChange(to: .dark)

        // Then
        #expect(context.model.systemAppearanceMode == .dark)
    }

    @Test("启动恢复图库后对账当前外观")
    func reconcilesAppearanceOnLibraryRestore() async {
        // Given
        let context = followTestContext(binding: .fixture(lightFileNames: ["follow.jpg"]))

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()

        // Then
        #expect(context.applier.applyCalls == [context.item.url])
        #expect(context.model.selectedWallpaperURL == context.item.url)
    }

    @Test("启动时注册外观观察器")
    func startsAppearanceObserver() async {
        // Given
        let context = followTestContext(started: false)

        // When
        context.model.startAppearanceFollowing()

        // Then
        #expect(context.observer.startCallCount == 1)
    }

    @Test("系统重复通知不会重复应用失败的壁纸")
    func deduplicatesRepeatedAppearanceCallbacks() async {
        // Given
        let context = followTestContext(binding: .fixture(darkFileNames: ["follow.jpg"]))
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .synchronizationPreparationFailed
        }
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.observer.simulateChange(to: .dark)
        await gate.waitUntilOccupied()

        // When
        context.observer.simulateChange(to: .dark)
        await gate.open()
        await context.model.waitForAppearanceFollow()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.item.url])
        #expect(context.model.isPresentingError == false)
    }

    private func followTestContext(
        binding: WallpaperAppearanceBinding = .empty,
        isEnabled: Bool = true,
        alreadySelected: Bool = false,
        started: Bool = true
    ) -> (
        model: ShimuAppModel,
        item: WallpaperItem,
        library: WallpaperLibraryLoadingSpyingStub,
        applier: DesktopWallpaperApplyingSpyingStub,
        observer: SystemAppearanceObservingSpyingStub,
        appearance: SystemAppearanceServicingSpyingStub
    ) {
        let item = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/Wallpapers/follow.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        library.appearanceBindingToReturn = binding
        let applier = DesktopWallpaperApplyingSpyingStub()
        let observer = SystemAppearanceObservingSpyingStub()
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .light
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = true
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library,
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            appearanceObserver: observer,
            isAppearanceFollowEnabled: { isEnabled },
            selectedWallpaperURL: alreadySelected ? item.url : nil
        )
        if started {
            model.startAppearanceFollowing()
        }
        return (model, item, library, applier, observer, appearance)
    }

    @Test("图库加载后读入绑定")
    func loadsWallpaperAppearanceBinding() async {
        // Given
        let context = bindingTestContext(binding: .fixture(lightFileNames: ["binding.jpg"]))

        // When
        await context.model.restoreWallpaperLibraryIfNeeded()

        // Then
        #expect(context.model.appearanceBindings == context.library.appearanceBindingToReturn)
    }

    @Test("失去文件夹权限后清除内存绑定")
    func clearsBindingsOnPermissionLoss() async {
        // Given
        let context = bindingTestContext(binding: .fixture(lightFileNames: ["binding.jpg"]))
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.library.restoreResultToReturn = .permissionLost(folderName: "Wallpapers")

        // When
        await context.model.refreshWallpaperLibrary()

        // Then
        #expect(context.model.appearanceBindings == .empty)
    }

    @Test("设置绑定同时更新内存和存储")
    func persistsWallpaperAppearanceBinding() async {
        // Given
        let context = bindingTestContext()
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.model.setAppearanceAssignment(true, for: context.item, mode: .light)

        // Then
        #expect(context.model.appearanceBindings.fileNames(for: .light) == [context.item.displayName])
        #expect(context.library.persistedAppearanceBindings == [context.model.appearanceBindings])
    }

    @Test("拒绝绑定图库以外的壁纸")
    func rejectsBindingOutsideLibrary() async {
        // Given
        let context = bindingTestContext()
        await context.model.restoreWallpaperLibraryIfNeeded()
        let outside = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/Other/binding.jpg"))

        // When
        context.model.setAppearanceAssignment(true, for: outside, mode: .light)

        // Then
        #expect(context.model.appearanceBindings == .empty)
        #expect(context.library.persistedAppearanceBindings.isEmpty)
    }

    @Test("壁纸应用过程中拒绝修改绑定")
    func rejectsBindingDuringWallpaperWrite() async {
        // Given
        let context = bindingTestContext()
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }
        await context.model.restoreWallpaperLibraryIfNeeded()
        let write = Task { await context.model.applyWallpaper(at: context.item.url) }
        await gate.waitUntilOccupied()

        // When
        context.model.setAppearanceAssignment(true, for: context.item, mode: .light)
        await gate.open()
        await write.value

        // Then
        #expect(context.model.appearanceBindings == .empty)
        #expect(context.library.persistedAppearanceBindings.isEmpty)
    }

    @Test("移出一种外观不影响另一种归属")
    func clearsOnlyOneAppearanceBinding() async {
        // Given
        let context = bindingTestContext(binding: .fixture(lightFileNames: ["binding.jpg"], darkFileNames: ["night.jpg"]))
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.model.setAppearanceAssignment(false, for: context.item, mode: .light)

        // Then
        #expect(context.model.appearanceBindings == .fixture(darkFileNames: ["night.jpg"]))
        #expect(context.library.persistedAppearanceBindings == [context.model.appearanceBindings])
    }

    @Test("一张卡片可同时查询到两种外观")
    func reportsBothBoundModes() async {
        // Given
        let context = bindingTestContext(binding: .fixture(lightFileNames: ["binding.jpg"], darkFileNames: ["binding.jpg"]))
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        let modes = context.model.boundModes(for: context.item)

        // Then
        #expect(modes == [.light, .dark])
    }

    private func bindingTestContext(
        binding: WallpaperAppearanceBinding = .empty
    ) -> (
        model: ShimuAppModel,
        item: WallpaperItem,
        library: WallpaperLibraryLoadingSpyingStub,
        applier: DesktopWallpaperApplyingSpyingStub
    ) {
        let item = WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/Wallpapers/binding.jpg"))
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "Wallpapers", items: [item])
        library.appearanceBindingToReturn = binding
        let applier = DesktopWallpaperApplyingSpyingStub()
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library
        )
        return (model, item, library, applier)
    }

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

    @Test("同一外观有多张时保持已归属的当前壁纸")
    func keepsCurrentWallpaperAmongMultipleAssigned() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(darkFileNames: ["a.jpg", "b.jpg"]),
            selectedFileName: "b.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls.isEmpty)
    }

    @Test("切到外观时优先使用该外观上次用过的壁纸")
    func appliesLastUsedWallpaperOnAppearanceChange() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(
                lightFileNames: ["c.jpg"],
                darkFileNames: ["a.jpg", "b.jpg"],
                lastUsedDarkFileName: "b.jpg"
            ),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.url("b.jpg")])
    }

    @Test("没有使用记录时按图库顺序取第一张")
    func appliesFirstAssignedWallpaperInLibraryOrder() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(darkFileNames: ["c.jpg", "b.jpg"]),
            selectedFileName: "a.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.url("b.jpg")])
    }

    @Test("手动换上的外观壁纸成为该外观下次的首选")
    func remembersManuallyAppliedWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(
                lightFileNames: ["c.jpg"],
                darkFileNames: ["a.jpg", "b.jpg"],
                lastUsedDarkFileName: "a.jpg"
            ),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        await context.model.applyWallpaper(at: context.url("b.jpg"))

        // When
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()
        context.observer.simulateChange(to: .light)
        await context.model.waitForAppearanceFollow()
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [
            context.url("b.jpg"),
            context.url("c.jpg"),
            context.url("b.jpg"),
        ])
        #expect(context.library.persistedAppearanceBindings.last?.lastUsedFileName(for: .dark) == "b.jpg")
    }

    @Test("把当前壁纸加入外观时记为该外观首选")
    func recordsCurrentWallpaperWhenAssigned() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(darkFileNames: ["a.jpg"]),
            selectedFileName: "b.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        context.model.setAppearanceAssignment(true, for: context.item("b.jpg"), mode: .dark)

        // Then
        #expect(context.model.appearanceBindings == .fixture(
            darkFileNames: ["a.jpg", "b.jpg"],
            lastUsedDarkFileName: "b.jpg"
        ))
        #expect(context.library.persistedAppearanceBindings == [context.model.appearanceBindings])
    }

    @Test("移出外观的壁纸不再被自动选中")
    func skipsRemovedWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(
                lightFileNames: ["c.jpg"],
                darkFileNames: ["a.jpg", "b.jpg"],
                lastUsedDarkFileName: "a.jpg"
            ),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.model.setAppearanceAssignment(false, for: context.item("a.jpg"), mode: .dark)

        // When
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.url("b.jpg")])
    }

    @Test("应用未归属外观的壁纸不写入绑定存储")
    func ignoresUsageOfUnassignedWallpaper() async {
        // Given
        let context = multiFollowTestContext(binding: .fixture(darkFileNames: ["a.jpg"]))
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.applyWallpaper(at: context.url("c.jpg"))

        // Then
        #expect(context.library.persistedAppearanceBindings.isEmpty)
    }

    @Test("仅在会换成另一张时提示将应用壁纸")
    func reportsWhetherAppearanceChangeReplacesWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(darkFileNames: ["a.jpg", "b.jpg"]),
            selectedFileName: "b.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        let whileAssigned = context.model.canApplyBoundWallpaper(for: .dark)

        // When
        await context.model.applyWallpaper(at: context.url("c.jpg"))

        // Then
        #expect(whileAssigned == false)
        #expect(context.model.canApplyBoundWallpaper(for: .dark))
    }

    @Test("点选只属于深色的壁纸时系统切到深色且桌面只写一次")
    func switchesAppearanceToMatchChosenWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))
        context.observer.simulateChange(to: .dark)
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.appearance.setModeCalls == [.dark])
        #expect(context.model.systemAppearanceMode == .dark)
        #expect(context.applier.applyCalls == [context.url("a.jpg")])
        #expect(context.model.selectedWallpaperURL == context.url("a.jpg"))
    }

    @Test("点选两种外观都归属的壁纸不切外观")
    func keepsAppearanceForWallpaperInBothModes() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["a.jpg", "c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))

        // Then
        #expect(context.appearance.setModeCalls.isEmpty)
        #expect(context.applier.applyCalls == [context.url("a.jpg")])
    }

    @Test("点选未归属或与当前外观一致的壁纸不切外观")
    func keepsAppearanceForUnassignedOrMatchingWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["b.jpg", "c.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))
        await context.model.applyWallpaper(at: context.url("b.jpg"))

        // Then
        #expect(context.appearance.setModeCalls.isEmpty)
        #expect(context.applier.applyCalls == [context.url("a.jpg"), context.url("b.jpg")])
    }

    @Test("关闭联动后点选壁纸不切外观")
    func respectsFollowPreferenceForChosenWallpaper() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg",
            isFollowEnabled: false
        )
        await context.model.restoreWallpaperLibraryIfNeeded()

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))

        // Then
        #expect(context.appearance.setModeCalls.isEmpty)
        #expect(context.applier.applyCalls == [context.url("a.jpg")])
    }

    @Test("壁纸写入失败时不切外观")
    func skipsAppearanceSwitchWhenWallpaperWriteFails() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.applier.resultToReturn = .synchronizationPreparationFailed

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))

        // Then
        #expect(context.appearance.setModeCalls.isEmpty)
        #expect(context.model.presentedError == .synchronizationPreparationFailed)
    }

    @Test("外观切换失败时保留已换上的壁纸并提示")
    func keepsWallpaperWhenAppearanceSwitchFails() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        context.appearance.setModeErrorToThrow = .permissionDenied

        // When
        await context.model.applyWallpaper(at: context.url("a.jpg"))

        // Then
        #expect(context.appearance.setModeCalls == [.dark])
        #expect(context.model.selectedWallpaperURL == context.url("a.jpg"))
        #expect(context.model.systemAppearanceMode == .light)
        #expect(context.model.appearanceError == .permissionDenied)
        #expect(context.model.failedAppearanceMode == .dark)
    }

    @Test("首次联动先显示自动化授权说明")
    func explainsAutomationBeforeFirstLinkedSwitch() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg",
            hasExplained: false
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        await context.model.applyWallpaper(at: context.url("a.jpg"))
        let setModeCallsBeforeConfirmation = context.appearance.setModeCalls

        // When
        await context.model.confirmAppearanceAutomationExplanation()

        // Then
        #expect(setModeCallsBeforeConfirmation.isEmpty)
        #expect(context.appearance.setModeCalls == [.dark])
        #expect(context.applier.applyCalls == [context.url("a.jpg")])
    }

    @Test("连续点选时被合并掉的壁纸不触发外观切换")
    func ignoresCoalescedIntermediateSelection() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }

        // When
        let firstClick = Task { @MainActor in
            await context.model.applyWallpaper(at: context.url("a.jpg"))
        }
        await gate.waitUntilOccupied()
        await context.model.applyWallpaper(at: context.url("c.jpg"))
        await gate.open()
        await firstClick.value

        // Then
        #expect(context.applier.applyCalls == [context.url("a.jpg"), context.url("c.jpg")])
        #expect(context.model.selectedWallpaperURL == context.url("c.jpg"))
        #expect(context.appearance.setModeCalls.isEmpty)
    }

    @Test("连续点选时按最终壁纸只切换一次外观")
    func switchesOnceForFinalCoalescedSelection() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }

        // When
        let firstClick = Task { @MainActor in
            await context.model.applyWallpaper(at: context.url("b.jpg"))
        }
        await gate.waitUntilOccupied()
        await context.model.applyWallpaper(at: context.url("a.jpg"))
        await gate.open()
        await firstClick.value

        // Then
        #expect(context.applier.applyCalls == [context.url("b.jpg"), context.url("a.jpg")])
        #expect(context.appearance.setModeCalls == [.dark])
    }

    @Test("自动写入期间排队的手动点选按最终壁纸联动")
    func followsManualSelectionQueuedDuringAutomaticWrite() async {
        // Given
        let context = multiFollowTestContext(
            binding: .fixture(lightFileNames: ["c.jpg"], darkFileNames: ["a.jpg"]),
            selectedFileName: "c.jpg"
        )
        await context.model.restoreWallpaperLibraryIfNeeded()
        let gate = AsyncGate()
        context.applier.applyHandler = { _ in
            await gate.wait()
            return .success
        }

        // When
        context.observer.simulateChange(to: .dark)
        await gate.waitUntilOccupied()
        await context.model.applyWallpaper(at: context.url("c.jpg"))
        await gate.open()
        await context.model.waitForAppearanceFollow()

        // Then
        #expect(context.applier.applyCalls == [context.url("a.jpg"), context.url("c.jpg")])
        #expect(context.appearance.setModeCalls == [.light])
    }

    private struct MultiFollowTestContext {
        let model: ShimuAppModel
        let items: [WallpaperItem]
        let library: WallpaperLibraryLoadingSpyingStub
        let applier: DesktopWallpaperApplyingSpyingStub
        let observer: SystemAppearanceObservingSpyingStub
        let appearance: SystemAppearanceServicingSpyingStub
        let explanationStore: AppearanceAutomationExplanationStoringSpyingStub

        func item(_ fileName: String) -> WallpaperItem {
            items.first { $0.displayName == fileName }!
        }

        func url(_ fileName: String) -> URL {
            item(fileName).url
        }
    }

    private func multiFollowTestContext(
        binding: WallpaperAppearanceBinding,
        selectedFileName: String? = nil,
        hasExplained: Bool = true,
        isFollowEnabled: Bool = true
    ) -> MultiFollowTestContext {
        let items = ["a.jpg", "b.jpg", "c.jpg"].map {
            WallpaperItem.fixture(url: URL(fileURLWithPath: "/tmp/Wallpapers/\($0)"))
        }
        let library = WallpaperLibraryLoadingSpyingStub()
        library.restoreResultToReturn = .loaded(folderName: "Wallpapers", items: items)
        library.appearanceBindingToReturn = binding
        let applier = DesktopWallpaperApplyingSpyingStub()
        let observer = SystemAppearanceObservingSpyingStub()
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = .light
        let explanationStore = AppearanceAutomationExplanationStoringSpyingStub()
        explanationStore.hasExplained = hasExplained
        let model = ShimuAppModel(
            wallpaperApplier: applier,
            resourceAccess: SecurityScopedResourceAccessingSpyingStub(),
            wallpaperLibrary: library,
            systemAppearance: appearance,
            appearanceExplanationStore: explanationStore,
            appearanceObserver: observer,
            isAppearanceFollowEnabled: { isFollowEnabled },
            selectedWallpaperURL: selectedFileName.map { URL(fileURLWithPath: "/tmp/Wallpapers/\($0)") }
        )
        model.startAppearanceFollowing()
        return MultiFollowTestContext(
            model: model,
            items: items,
            library: library,
            applier: applier,
            observer: observer,
            appearance: appearance,
            explanationStore: explanationStore
        )
    }
}
