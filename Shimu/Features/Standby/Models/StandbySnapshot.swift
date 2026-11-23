import CoreGraphics
import Foundation

/// What standby changed, so it can be undone on exit or after a crash.
nonisolated struct StandbySnapshot: Codable, Equatable, Sendable {
    struct BuiltInDisplayState: Codable, Equatable, Sendable {
        var displayID: CGDirectDisplayID
        var brightness: Float
        /// nil when the display has no ambient light sensor or the state could not be read.
        var isAutoBrightnessEnabled: Bool?
    }

    var mode: StandbyMode
    var builtInDisplay: BuiltInDisplayState?
    var disabledDisplayIDs: [CGDirectDisplayID]

    var isEmpty: Bool {
        builtInDisplay == nil && disabledDisplayIDs.isEmpty
    }
}
