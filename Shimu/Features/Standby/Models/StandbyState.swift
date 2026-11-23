import Foundation

nonisolated enum StandbyState: Equatable, Sendable {
    case inactive
    case entering
    case active
    case exiting

    var isTransitioning: Bool {
        switch self {
        case .entering, .exiting: true
        case .inactive, .active: false
        }
    }
}
