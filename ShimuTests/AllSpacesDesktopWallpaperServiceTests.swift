import Foundation
import Testing
@testable import Shimu

@Suite("换壁纸后应用到所有空间")
@MainActor
struct AllSpacesDesktopWallpaperServiceTests {
    private let firstURL = URL(fileURLWithPath: "/tmp/Wallpapers/first.jpg")
    private let secondURL = URL(fileURLWithPath: "/tmp/Wallpapers/second.jpg")
    private let thirdURL = URL(fileURLWithPath: "/tmp/Wallpapers/third.jpg")

    private func makeService(
        isEnabled: Bool = true
    ) -> (
        service: AllSpacesDesktopWallpaperService,
        inner: DesktopWallpaperApplyingSpyingStub,
        allSpaces: WallpaperAllSpacesApplyingSpyingStub
    ) {
        let inner = DesktopWallpaperApplyingSpyingStub()
        let allSpaces = WallpaperAllSpacesApplyingSpyingStub()
        let service = AllSpacesDesktopWallpaperService(
            wallpaper: inner,
            allSpaces: allSpaces,
            isEnabled: { isEnabled },
            settleDelay: .zero
        )
        return (service, inner, allSpaces)
    }

    @Test("开启时换壁纸成功后应用到所有空间")
    func appliesToAllSpacesAfterSuccess() async {
        // Given
        let context = makeService()

        // When
        let result = await context.service.applyWallpaper(at: firstURL)
        await context.service.waitForPendingFanOut()

        // Then
        #expect(result == .success)
        #expect(context.inner.applyCalls == [firstURL])
        #expect(context.allSpaces.appliedURLs == [firstURL])
        #expect(context.service.lastResult == .applied(updatedEntries: 1))
    }

    @Test("关闭时只换当前空间")
    func skipsWhenDisabled() async {
        // Given
        let context = makeService(isEnabled: false)

        // When
        _ = await context.service.applyWallpaper(at: firstURL)
        await context.service.waitForPendingFanOut()

        // Then
        #expect(context.inner.applyCalls == [firstURL])
        #expect(context.allSpaces.appliedURLs.isEmpty)
    }

    @Test("换壁纸失败时不改其他空间")
    func skipsAfterFailure() async {
        // Given
        let context = makeService()
        context.inner.resultToReturn = .applyFailed(screenID: 1)

        // When
        let result = await context.service.applyWallpaper(at: firstURL)
        await context.service.waitForPendingFanOut()

        // Then
        #expect(result == .applyFailed(screenID: 1))
        #expect(context.allSpaces.appliedURLs.isEmpty)
    }

    @Test("不等待其他空间写完就返回结果")
    func returnsWithoutWaitingForFanOut() async {
        // Given
        let context = makeService()
        let gate = AsyncGate()
        context.allSpaces.applyHandler = { _ in
            await gate.wait()
            return .applied(updatedEntries: 1)
        }

        // When
        let result = await context.service.applyWallpaper(at: firstURL)
        await gate.waitUntilOccupied()

        // Then
        #expect(result == .success)
        #expect(context.service.lastResult == nil)
        await gate.open()
        await context.service.waitForPendingFanOut()
        #expect(context.service.lastResult == .applied(updatedEntries: 1))
    }

    @Test("连续换壁纸时只把最后一张应用到所有空间")
    func coalescesRapidChanges() async {
        // Given
        let context = makeService()
        let gate = AsyncGate()
        context.allSpaces.applyHandler = { _ in
            await gate.wait()
            return .applied(updatedEntries: 1)
        }
        _ = await context.service.applyWallpaper(at: firstURL)
        await gate.waitUntilOccupied()

        // When
        _ = await context.service.applyWallpaper(at: secondURL)
        _ = await context.service.applyWallpaper(at: thirdURL)
        await gate.open()
        await context.service.waitForPendingFanOut()

        // Then
        #expect(context.inner.applyCalls == [firstURL, secondURL, thirdURL])
        #expect(context.allSpaces.appliedURLs == [firstURL, thirdURL])
    }
}
