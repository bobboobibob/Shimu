import Foundation

nonisolated struct ResolvedDesktopSceneBookmark: Equatable, Sendable {
    let url: URL
    let isStale: Bool
}

