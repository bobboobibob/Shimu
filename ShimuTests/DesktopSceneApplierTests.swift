import Foundation
import Testing
@testable import Shimu

@Suite("桌面场景应用协调")
@MainActor
struct DesktopSceneApplierTests {
    @Test("目标外观相同时只应用壁纸")
    func appliesWallpaperWithoutRedundantAppearanceWrite() async {
        // Given
        let dependencies = makeDependencies(currentMode: .dark)
        let scene = DesktopScene.fixture(appearance: .dark)

        // When
        let outcome = await dependencies.applier.apply(scene)

        // Then
        #expect(outcome.result == .success)
        #expect(dependencies.appearance.setModeCalls.isEmpty)
        #expect(dependencies.wallpaper.applyCalls == [dependencies.resolvedURL])
        #expect(dependencies.resourceAccess.stoppedURLs == [dependencies.resolvedURL])
    }

    @Test("目标外观不同先切外观再应用壁纸")
    func changesAppearanceThenWallpaper() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        let scene = DesktopScene.fixture(appearance: .dark)

        // When
        let outcome = await dependencies.applier.apply(scene)

        // Then
        #expect(outcome.result == .success)
        #expect(dependencies.appearance.setModeCalls == [.dark])
        #expect(dependencies.wallpaper.applyCalls == [dependencies.resolvedURL])
    }

    @Test("外观权限预检失败时不修改壁纸")
    func preflightFailureDoesNotChangeWallpaper() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        dependencies.appearance.currentModeErrorToThrow = .permissionDenied

        // When
        let outcome = await dependencies.applier.apply(.fixture(appearance: .dark))

        // Then
        #expect(outcome.result == .failedAndRestored(stage: .appearancePreflight))
        #expect(dependencies.appearance.setModeCalls.isEmpty)
        #expect(dependencies.wallpaper.applyCalls.isEmpty)
    }

    @Test("壁纸失败后恢复原外观")
    func restoresAppearanceAfterWallpaperFailure() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        dependencies.wallpaper.resultToReturn = .applyFailed(screenID: 2)

        // When
        let outcome = await dependencies.applier.apply(.fixture(appearance: .dark))

        // Then
        #expect(outcome.result == .failedAndRestored(stage: .wallpaperChange))
        #expect(dependencies.appearance.setModeCalls == [.dark, .light])
    }

    @Test("壁纸与外观回滚失败时报告全部未恢复组件")
    func reportsIncompleteRollback() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        dependencies.wallpaper.resultToReturn = .rollbackPartiallyFailed(
            applyScreenID: 2,
            rollbackScreenIDs: [1]
        )
        dependencies.appearance.setModeErrorsByCallIndex = [1: .executionFailed]

        // When
        let outcome = await dependencies.applier.apply(.fixture(appearance: .dark))

        // Then
        #expect(outcome.result == .failedAndRollbackIncomplete(
            stage: .wallpaperChange,
            rollbackFailures: [.wallpaper, .appearance]
        ))
    }

    @Test("stale 文件书签在成功结果中返回新数据")
    func returnsRefreshedBookmark() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        dependencies.bookmarkClient.resolvedBookmarkToReturn = .init(
            url: dependencies.resolvedURL,
            isStale: true
        )
        dependencies.bookmarkClient.createdDataToReturn = Data([9, 9])

        // When
        let outcome = await dependencies.applier.apply(.fixture(appearance: .light))

        // Then
        #expect(outcome.result == .success)
        #expect(outcome.refreshedBookmark == Data([9, 9]))
    }

    @Test("文件不可用时不读取或修改外观")
    func rejectsUnavailableWallpaperFile() async {
        // Given
        let dependencies = makeDependencies(currentMode: .light)
        dependencies.validator.isValidToReturn = false

        // When
        let outcome = await dependencies.applier.apply(.fixture())

        // Then
        #expect(outcome.result == .failedAndRestored(stage: .wallpaperFile))
        #expect(dependencies.appearance.currentModeCallCount == 0)
        #expect(dependencies.wallpaper.applyCalls.isEmpty)
    }

    private func makeDependencies(currentMode: SystemAppearanceMode) -> DesktopSceneApplierTestDependencies {
        let resolvedURL = URL(fileURLWithPath: "/tmp/scene.jpg")
        let bookmarkClient = DesktopSceneBookmarkingSpyingStub()
        bookmarkClient.resolvedBookmarkToReturn = .init(url: resolvedURL, isStale: false)
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let validator = DesktopSceneWallpaperValidatingSpyingStub()
        let appearance = SystemAppearanceServicingSpyingStub()
        appearance.currentModeToReturn = currentMode
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        return DesktopSceneApplierTestDependencies(
            applier: DesktopSceneApplier(
                bookmarkClient: bookmarkClient,
                resourceAccess: resourceAccess,
                validator: validator,
                appearance: appearance,
                wallpaper: wallpaper
            ),
            resolvedURL: resolvedURL,
            bookmarkClient: bookmarkClient,
            resourceAccess: resourceAccess,
            validator: validator,
            appearance: appearance,
            wallpaper: wallpaper
        )
    }
}
