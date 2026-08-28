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
}
