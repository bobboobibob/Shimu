import Foundation

@MainActor
protocol DesktopSceneBookmarking: AnyObject {
    func createBookmark(for url: URL) throws -> Data
    func resolveBookmark(_ data: Data) throws -> ResolvedDesktopSceneBookmark
}

