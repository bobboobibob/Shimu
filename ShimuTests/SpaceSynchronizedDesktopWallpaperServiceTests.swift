import Foundation
import Testing
@testable import Shimu

@Suite("桌面空间壁纸同步协调")
@MainActor
struct SpaceSynchronizedDesktopWallpaperServiceTests {
    private let notificationName = Notification.Name("ShimuSpaceDidChangeForTests")

    @Test("用户应用成功后保存新书签")
    func savesBookmarkAfterSuccessfulUserApplication() async {
        // Given
        let imageURL = URL(fileURLWithPath: "/tmp/new.jpg")
        let bookmark = Data([2, 4, 6])
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToCreate = bookmark
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        let result = await service.applyWallpaper(at: imageURL)

        // Then
        #expect(result == .success)
        #expect(wallpaper.applyCalls == [imageURL])
        #expect(bookmarks.createdURLs == [imageURL])
        #expect(bookmarks.savedBookmarks == [bookmark])
    }

    @Test("书签创建失败时不更改壁纸")
    func rejectsUserApplicationWhenBookmarkCreationFails() async {
        // Given
        let imageURL = URL(fileURLWithPath: "/tmp/new.jpg")
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.createErrorToThrow = CocoaError(.fileWriteUnknown)
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        let result = await service.applyWallpaper(at: imageURL)

        // Then
        #expect(result == .synchronizationPreparationFailed)
        #expect(wallpaper.applyCalls.isEmpty)
        #expect(bookmarks.savedBookmarks.isEmpty)
    }

    @Test("底层失败时保留旧书签")
    func preservesPreviousBookmarkAfterWallpaperFailure() async {
        // Given
        let oldBookmark = Data([1])
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        wallpaper.resultToReturn = .applyFailed(screenID: 7)
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = oldBookmark
        bookmarks.bookmarkToCreate = Data([2])
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        let result = await service.applyWallpaper(at: URL(fileURLWithPath: "/tmp/new.jpg"))

        // Then
        #expect(result == .applyFailed(screenID: 7))
        #expect(bookmarks.savedBookmarks.isEmpty)
        #expect(bookmarks.load() == oldBookmark)
    }

    @Test("没有已保存书签时 Space 变化不写壁纸")
    func ignoresSpaceChangeWithoutStoredBookmark() async {
        // Given
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let service = makeService(wallpaper: wallpaper)

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls.isEmpty)
    }

    @Test("同步偏好关闭时 Space 变化不写壁纸")
    func ignoresSpaceChangeWhenSynchronizationIsDisabled() async {
        // Given
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = Data([1])
        let service = makeService(
            wallpaper: wallpaper,
            bookmarks: bookmarks,
            isSynchronizationEnabled: { false }
        )

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls.isEmpty)
        #expect(bookmarks.loadCallCount == 0)
    }

    @Test("Space 变化时配对资源访问并应用已保存壁纸")
    func appliesStoredWallpaperWithBalancedResourceAccess() async {
        // Given
        let imageURL = URL(fileURLWithPath: "/tmp/stored.jpg")
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = Data([1])
        bookmarks.resolvedBookmarkToReturn = .init(url: imageURL, isStale: false)
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        let service = makeService(
            wallpaper: wallpaper,
            bookmarks: bookmarks,
            resourceAccess: resourceAccess
        )

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls == [imageURL])
        #expect(resourceAccess.startedURLs == [imageURL])
        #expect(resourceAccess.stoppedURLs == [imageURL])
    }

    @Test("安全作用域不可用但文件可读时仍同步")
    func appliesReadableFileWithoutDirectSecurityScope() async {
        // Given
        let imageURL = URL(fileURLWithPath: "/tmp/readable.jpg")
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = Data([1])
        bookmarks.resolvedBookmarkToReturn = .init(url: imageURL, isStale: false)
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        resourceAccess.startResultToReturn = false
        let service = makeService(
            wallpaper: wallpaper,
            bookmarks: bookmarks,
            resourceAccess: resourceAccess,
            isReadableFile: { _ in true }
        )

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls == [imageURL])
        #expect(resourceAccess.stoppedURLs.isEmpty)
    }

    @Test("安全作用域与文件读取均不可用时静默保留书签")
    func preservesBookmarkWhenFileIsUnreadable() async {
        // Given
        let bookmark = Data([1])
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = bookmark
        let resourceAccess = SecurityScopedResourceAccessingSpyingStub()
        resourceAccess.startResultToReturn = false
        let service = makeService(
            wallpaper: wallpaper,
            bookmarks: bookmarks,
            resourceAccess: resourceAccess,
            isReadableFile: { _ in false }
        )

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls.isEmpty)
        #expect(resourceAccess.stoppedURLs.isEmpty)
        #expect(bookmarks.load() == bookmark)
    }

    @Test("stale 书签仅在壁纸成功后刷新")
    func refreshesStaleBookmarkOnlyAfterSuccessfulSynchronization() async {
        // Given
        let imageURL = URL(fileURLWithPath: "/tmp/stale.jpg")
        let oldBookmark = Data([1])
        let refreshedBookmark = Data([9])
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        wallpaper.resultToReturn = .applyFailed(screenID: 3)
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = oldBookmark
        bookmarks.bookmarkToCreate = refreshedBookmark
        bookmarks.resolvedBookmarkToReturn = .init(url: imageURL, isStale: true)
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        await service.synchronizeAfterSpaceChange()
        wallpaper.resultToReturn = .success
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(wallpaper.applyCalls == [imageURL, imageURL])
        #expect(bookmarks.savedBookmarks == [refreshedBookmark])
    }

    @Test("损坏书签会被移除")
    func removesCorruptBookmark() async {
        // Given
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = Data([1])
        bookmarks.resolveErrorToThrow = CocoaError(.fileReadCorruptFile)
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        await service.synchronizeAfterSpaceChange()

        // Then
        #expect(bookmarks.removeCallCount == 1)
        #expect(wallpaper.applyCalls.isEmpty)
    }

    @Test("连续 Space 变化合并为一次串行补写")
    func coalescesRepeatedSpaceChangesWithoutConcurrentWallpaperWrites() async {
        // Given
        let userURL = URL(fileURLWithPath: "/tmp/user.jpg")
        let synchronizedURL = URL(fileURLWithPath: "/tmp/synchronized.jpg")
        let gate = AsyncGate()
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        var activeCallCount = 0
        var maximumActiveCallCount = 0
        var callCount = 0
        wallpaper.applyHandler = { _ in
            activeCallCount += 1
            maximumActiveCallCount = max(maximumActiveCallCount, activeCallCount)
            callCount += 1
            if callCount == 1 {
                await gate.wait()
            }
            activeCallCount -= 1
            return .success
        }
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.resolvedBookmarkToReturn = .init(url: synchronizedURL, isStale: false)
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        let userTask = Task { @MainActor in
            await service.applyWallpaper(at: userURL)
        }
        await gate.waitUntilOccupied()
        service.enqueueSpaceSynchronizationForTesting()
        service.enqueueSpaceSynchronizationForTesting()
        service.enqueueSpaceSynchronizationForTesting()
        await gate.open()
        _ = await userTask.value
        await service.waitUntilIdle()

        // Then
        #expect(wallpaper.applyCalls == [userURL, synchronizedURL])
        #expect(maximumActiveCallCount == 1)
    }

    @Test("用户操作完成后使用刚保存的新书签补写")
    func prioritizesUserApplicationBeforePendingSpaceSynchronization() async {
        // Given
        let userURL = URL(fileURLWithPath: "/tmp/latest.jpg")
        let oldBookmark = Data([1])
        let newBookmark = Data([2])
        let gate = AsyncGate()
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        var callCount = 0
        wallpaper.applyHandler = { _ in
            callCount += 1
            if callCount == 1 {
                await gate.wait()
            }
            return .success
        }
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = oldBookmark
        bookmarks.createHandler = { _ in newBookmark }
        bookmarks.resolveHandler = { data in
            #expect(data == newBookmark)
            return .init(url: userURL, isStale: false)
        }
        let service = makeService(wallpaper: wallpaper, bookmarks: bookmarks)

        // When
        let userTask = Task { @MainActor in
            await service.applyWallpaper(at: userURL)
        }
        await gate.waitUntilOccupied()
        service.enqueueSpaceSynchronizationForTesting()
        await gate.open()
        let result = await userTask.value
        await service.waitUntilIdle()

        // Then
        #expect(result == .success)
        #expect(wallpaper.applyCalls == [userURL, userURL])
        #expect(bookmarks.resolvedBookmarks == [newBookmark])
    }

    @Test("重复 start 只注册一条通知消费链")
    func startsNotificationObservationOnlyOnce() async {
        // Given
        let center = NotificationCenter()
        let gate = AsyncGate()
        let wallpaper = DesktopWallpaperApplyingSpyingStub()
        wallpaper.applyHandler = { _ in
            await gate.wait()
            return .success
        }
        let bookmarks = ActiveWallpaperBookmarkStoringSpyingStub()
        bookmarks.bookmarkToLoad = Data([1])
        let service = makeService(
            wallpaper: wallpaper,
            bookmarks: bookmarks,
            notificationCenter: center
        )

        // When
        service.start()
        service.start()
        center.post(name: notificationName, object: nil)
        await gate.waitUntilOccupied()
        await gate.open()
        await service.waitUntilIdle()

        // Then
        #expect(service.observationRegistrationCount == 1)
        #expect(wallpaper.applyCalls.count == 1)
    }

    private func makeService(
        wallpaper: DesktopWallpaperApplyingSpyingStub = DesktopWallpaperApplyingSpyingStub(),
        bookmarks: ActiveWallpaperBookmarkStoringSpyingStub = ActiveWallpaperBookmarkStoringSpyingStub(),
        resourceAccess: SecurityScopedResourceAccessingSpyingStub = SecurityScopedResourceAccessingSpyingStub(),
        notificationCenter: NotificationCenter = NotificationCenter(),
        isSynchronizationEnabled: @escaping @MainActor () -> Bool = { true },
        isReadableFile: @escaping @MainActor (URL) -> Bool = { _ in true }
    ) -> SpaceSynchronizedDesktopWallpaperService {
        SpaceSynchronizedDesktopWallpaperService(
            wallpaper: wallpaper,
            bookmarkStore: bookmarks,
            resourceAccess: resourceAccess,
            notificationCenter: notificationCenter,
            notificationName: notificationName,
            isSynchronizationEnabled: isSynchronizationEnabled,
            isReadableFile: isReadableFile
        )
    }
}
