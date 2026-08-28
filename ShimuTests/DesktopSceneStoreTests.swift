import Foundation
import Testing
@testable import Shimu

@Suite("桌面场景存储")
struct DesktopSceneStoreTests {
    @Test("保存后可完整读取场景")
    func savesAndLoadsScenes() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "save-load")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let fileURL = folderURL.appending(path: "desktop-scenes.json")
        let scene = DesktopScene.fixture(name: "工作")
        let store = DesktopSceneStore(fileURL: fileURL)

        // When
        try await store.save([scene])
        let loaded = try await store.load()

        // Then
        #expect(loaded == [scene])
    }

    @Test("损坏 JSON 报错且不会被自动覆盖")
    func preservesCorruptedJSON() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "corrupt")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let fileURL = folderURL.appending(path: "desktop-scenes.json")
        let corruptedData = Data("{broken-json".utf8)
        try corruptedData.write(to: fileURL)
        let store = DesktopSceneStore(fileURL: fileURL)

        // Then
        await #expect(throws: DesktopSceneStoreError.decodingFailed) {
            try await store.load()
        }
        #expect(try Data(contentsOf: fileURL) == corruptedData)
    }

    @Test("未知 schema 不会被当成空数据")
    func rejectsUnknownSchema() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "schema")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let fileURL = folderURL.appending(path: "desktop-scenes.json")
        let data = try JSONEncoder().encode(
            DesktopSceneDocument(schemaVersion: 99, scenes: [])
        )
        try data.write(to: fileURL)
        let store = DesktopSceneStore(fileURL: fileURL)

        // Then
        await #expect(throws: DesktopSceneStoreError.unsupportedSchema) {
            try await store.load()
        }
    }

    @Test("不存在存储文件时返回空数组")
    func returnsEmptyWhenFileDoesNotExist() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "missing")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let store = DesktopSceneStore(
            fileURL: folderURL.appending(path: "desktop-scenes.json")
        )

        // Then
        #expect(try await store.load().isEmpty)
    }

    private func makeTemporaryDirectory(named name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "Shimu-scenes-\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

