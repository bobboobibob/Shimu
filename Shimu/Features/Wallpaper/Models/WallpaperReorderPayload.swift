import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct WallpaperReorderPayload: Codable, Sendable, Transferable {
    static let contentType = UTType(
        exportedAs: "com.alcolife.shimu.wallpaper-reorder"
    )

    let sourceURL: URL

    init(sourceURL: URL) {
        self.sourceURL = sourceURL.standardizedFileURL
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: contentType)
    }

    func makeItemProvider() -> NSItemProvider? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }

        let provider = NSItemProvider()
        provider.registerDataRepresentation(
            forTypeIdentifier: Self.contentType.identifier,
            visibility: .ownProcess
        ) { completionHandler in
            completionHandler(data, nil)
            return nil
        }
        return provider
    }
}
