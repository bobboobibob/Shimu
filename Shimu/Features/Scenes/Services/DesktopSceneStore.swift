import Foundation

actor DesktopSceneStore: DesktopSceneStoring {
    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? URL.applicationSupportDirectory
            .appending(path: "com.alcolife.shimu", directoryHint: .isDirectory)
            .appending(path: "desktop-scenes.json")
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() async throws -> [DesktopScene] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw DesktopSceneStoreError.decodingFailed
        }

        let document: DesktopSceneDocument
        do {
            document = try decoder.decode(DesktopSceneDocument.self, from: data)
        } catch {
            throw DesktopSceneStoreError.decodingFailed
        }
        guard document.schemaVersion == 1 else {
            throw DesktopSceneStoreError.unsupportedSchema
        }
        return DesktopScene.sortedForDisplay(document.scenes)
    }

    func save(_ scenes: [DesktopScene]) async throws {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let document = DesktopSceneDocument(
                scenes: DesktopScene.sortedForDisplay(scenes)
            )
            let data = try encoder.encode(document)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            throw DesktopSceneStoreError.writeFailed
        }
    }
}

