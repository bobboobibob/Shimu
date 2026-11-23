import Foundation

nonisolated enum StandbyState: Equatable, Sendable {
    case inactive
    case entering(StandbyMode)
    case active(StandbyMode)
    case exiting(StandbyMode)

    var activeMode: StandbyMode? {
        if case .active(let mode) = self { mode } else { nil }
    }

    var isTransitioning: Bool {
        switch self {
        case .entering, .exiting: true
        case .inactive, .active: false
        }
    }
}
