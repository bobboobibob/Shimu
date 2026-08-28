import AppKit
import Testing
@testable import Shimu

@Suite("桌面壁纸服务")
@MainActor
struct DesktopWallpaperServiceTests {
    @Test("单显示器应用成功并保留显示选项")
    func appliesToOneScreen() async {
        // Given
        let originalURL = URL(fileURLWithPath: "/tmp/original.jpg")
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = [1]
        client.snapshotsByScreenID = [
            1: .fixture(screenID: 1, wallpaperURL: originalURL, allowsClipping: true),
        ]
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: targetURL)

        // Then
        #expect(result == .success)
        #expect(client.setCalls.count == 1)
        #expect(client.setCalls.first?.imageURL == targetURL)
        #expect(client.setCalls.first?.screenID == 1)
        #expect(client.setCalls.first?.options[.allowClipping] as? Bool == true)
    }

    @Test("双显示器全部应用成功")
    func appliesToAllScreens() async {
        // Given
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = [11, 22]
        client.snapshotsByScreenID = [
            11: .fixture(screenID: 11, wallpaperURL: URL(fileURLWithPath: "/tmp/one.jpg"), allowsClipping: true),
            22: .fixture(screenID: 22, wallpaperURL: URL(fileURLWithPath: "/tmp/two.jpg"), allowsClipping: false),
        ]
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: targetURL)

        // Then
        #expect(result == .success)
        #expect(client.setCalls.map(\.screenID) == [11, 22])
        #expect(client.setCalls.map(\.imageURL) == [targetURL, targetURL])
        #expect(client.setCalls[0].options[.allowClipping] as? Bool == true)
        #expect(client.setCalls[1].options[.allowClipping] as? Bool == false)
    }

    @Test("第二块显示器失败时恢复第一块")
    func restoresChangedScreensAfterApplyFailure() async {
        // Given
        let firstOriginalURL = URL(fileURLWithPath: "/tmp/one.jpg")
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = [1, 2]
        client.snapshotsByScreenID = [
            1: .fixture(screenID: 1, wallpaperURL: firstOriginalURL, allowsClipping: true),
            2: .fixture(screenID: 2, wallpaperURL: URL(fileURLWithPath: "/tmp/two.jpg"), allowsClipping: false),
        ]
        client.setFailureCallIndices = [1]
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: targetURL)

        // Then
        #expect(result == .applyFailed(screenID: 2))
        #expect(client.setCalls.map(\.screenID) == [1, 2, 1])
        #expect(client.setCalls.map(\.imageURL) == [targetURL, targetURL, firstOriginalURL])
        #expect(client.setCalls[2].options[.allowClipping] as? Bool == true)
    }

    @Test("应用和恢复都失败时报告部分恢复失败")
    func reportsRollbackFailure() async {
        // Given
        let targetURL = URL(fileURLWithPath: "/tmp/target.jpg")
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = [1, 2]
        client.snapshotsByScreenID = [
            1: .fixture(screenID: 1, wallpaperURL: URL(fileURLWithPath: "/tmp/one.jpg"), allowsClipping: true),
            2: .fixture(screenID: 2, wallpaperURL: URL(fileURLWithPath: "/tmp/two.jpg"), allowsClipping: false),
        ]
        client.setFailureCallIndices = [1, 2]
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: targetURL)

        // Then
        #expect(result == .rollbackPartiallyFailed(applyScreenID: 2, rollbackScreenIDs: [1]))
    }

    @Test("没有显示器时不调用设置 API")
    func rejectsMissingScreens() async {
        // Given
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = []
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: URL(fileURLWithPath: "/tmp/target.jpg"))

        // Then
        #expect(result == .noScreens)
        #expect(client.snapshotCalls.isEmpty)
        #expect(client.setCalls.isEmpty)
    }

    @Test("快照失败发生在任何写入之前")
    func stopsBeforeApplyingWhenSnapshotFails() async {
        // Given
        let client = DesktopWallpaperClientSpyingStub()
        client.activeScreenIDsToReturn = [1, 2]
        client.snapshotsByScreenID = [
            1: .fixture(screenID: 1, wallpaperURL: URL(fileURLWithPath: "/tmp/one.jpg")),
        ]
        client.snapshotFailureScreenIDs = [2]
        let service = DesktopWallpaperService(client: client)

        // When
        let result = await service.applyWallpaper(at: URL(fileURLWithPath: "/tmp/target.jpg"))

        // Then
        #expect(result == .snapshotFailed(screenID: 2))
        #expect(client.setCalls.isEmpty)
    }
}
