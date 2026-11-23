import Foundation
import os

@MainActor
protocol WallpaperAllSpacesApplying: AnyObject {
    func applyToAllSpaces(imageURL: URL) async -> WallpaperAllSpacesResult
}

@MainActor
final class LiveWallpaperAllSpacesService: WallpaperAllSpacesApplying {
    private let worker: WallpaperAllSpacesWorker
    private let logger = Logger(subsystem: "com.alcolife.shimu", category: "AllSpaces")

    init(worker: WallpaperAllSpacesWorker = .live()) {
        self.worker = worker
    }

    func applyToAllSpaces(imageURL: URL) async -> WallpaperAllSpacesResult {
        let result = await worker.apply(imageURL: imageURL)
        logger.log("All-Spaces wallpaper result: \(String(describing: result), privacy: .public)")
        return result
    }
}
