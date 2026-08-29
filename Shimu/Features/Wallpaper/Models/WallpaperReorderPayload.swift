import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct WallpaperReorderPayload: Codable, Sendable, Transferable {
    private static let contentType = UTType(
        exportedAs: "com.alcolife.shimu.wallpaper-reorder"
    )

    let sourceURL: URL

    init(sourceURL: URL) {
        self.sourceURL = sourceURL.standardizedFileURL
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: contentType)
    }
}
