import Foundation
import Testing
@testable import Shimu

/// Records restarts and lets a test simulate WallpaperAgent rewriting the store while it restarts.
actor WallpaperAgentRestartingSpy: WallpaperAgentRestarting {
    private(set) var waitCount = 0
    private(set) var restartCount = 0
    private let onRestart: @Sendable (Int) throws -> Void

    init(onRestart: @escaping @Sendable (Int) throws -> Void = { _ in }) {
        self.onRestart = onRestart
    }

    func waitUntilRestartAllowed() async {
        waitCount += 1
    }

    func restart() async throws {
        restartCount += 1
        try onRestart(restartCount)
    }
}

@Suite("所有空间壁纸写入流程")
struct WallpaperAllSpacesWorkerTests {
    private let newURL = URL(fileURLWithPath: WallpaperStoreFixture.newPath)

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "shimu-all-spaces-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func makeWorker(
        directory: URL,
        restarter: WallpaperAgentRestartingSpy
    ) -> WallpaperAllSpacesWorker {
        WallpaperAllSpacesWorker(
            storeURL: directory.appending(path: "Index.plist"),
            backupURL: directory.appending(path: "Backup/Index.plist"),
            restarter: restarter,
            pollInterval: .milliseconds(5),
            recordTimeout: .milliseconds(50)
        )
    }

    @Test("写入后重启系统壁纸服务并确认生效")
    func writesRestartsAndVerifies() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = WallpaperStoreFixture.afterPublicAPIWrite()
        try original.write(to: directory.appending(path: "Index.plist"))
        let restarter = WallpaperAgentRestartingSpy()
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .applied(updatedEntries: 3))
        #expect(await restarter.restartCount == 1)
        let written = try Data(contentsOf: worker.storeURL)
        #expect(WallpaperStoreFixture.desktopPaths(in: written).values.allSatisfy { $0 == WallpaperStoreFixture.newPath })
        #expect(try Data(contentsOf: directory.appending(path: "Backup/Index.plist")) == original)
    }

    @Test("已全部一致时不写入也不重启")
    func skipsWhenAlreadyApplied() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let new = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.newPath)
        try WallpaperStoreFixture.store(
            displays: ["D1": new],
            spaces: ["S1": (defaultDesktop: new, displays: ["D1": new])]
        ).write(to: directory.appending(path: "Index.plist"))
        let restarter = WallpaperAgentRestartingSpy()
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .alreadyApplied)
        #expect(await restarter.restartCount == 0)
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: "Backup/Index.plist").path))
    }

    @Test("系统服务改回旧记录时再写一次")
    func retriesWhenAgentRevertsOnce() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Index.plist")
        let original = WallpaperStoreFixture.afterPublicAPIWrite()
        try original.write(to: storeURL)
        let restarter = WallpaperAgentRestartingSpy { restartNumber in
            if restartNumber == 1 { try original.write(to: storeURL) }
        }
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .applied(updatedEntries: 3))
        #expect(await restarter.restartCount == 2)
    }

    @Test("系统服务一直改回时停止重试")
    func stopsWhenAgentKeepsReverting() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Index.plist")
        let original = WallpaperStoreFixture.afterPublicAPIWrite()
        try original.write(to: storeURL)
        let restarter = WallpaperAgentRestartingSpy { _ in try original.write(to: storeURL) }
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .notPersisted)
        #expect(await restarter.restartCount == 2)
    }

    @Test("重启失败时报告")
    func reportsRestartFailure() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try WallpaperStoreFixture.afterPublicAPIWrite().write(to: directory.appending(path: "Index.plist"))
        let restarter = WallpaperAgentRestartingSpy { _ in throw WallpaperAgentRestartError.relaunchTimedOut }
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .restartFailed)
    }

    @Test("系统一直没有记录新壁纸时不写入")
    func givesUpWhenWallpaperIsNeverRecorded() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let old = WallpaperStoreFixture.desktopEntry(WallpaperStoreFixture.oldPath)
        let original = WallpaperStoreFixture.store(
            displays: ["D1": old],
            spaces: ["S1": (defaultDesktop: old, displays: ["D1": old])]
        )
        try original.write(to: directory.appending(path: "Index.plist"))
        let restarter = WallpaperAgentRestartingSpy()
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .wallpaperNotRecorded)
        #expect(await restarter.restartCount == 0)
        #expect(try Data(contentsOf: worker.storeURL) == original)
    }

    @Test("记录文件不存在时不重启")
    func reportsMissingStore() async throws {
        // Given
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let restarter = WallpaperAgentRestartingSpy()
        let worker = makeWorker(directory: directory, restarter: restarter)

        // When
        let result = await worker.apply(imageURL: newURL)

        // Then
        #expect(result == .storeUnavailable)
        #expect(await restarter.restartCount == 0)
    }
}
