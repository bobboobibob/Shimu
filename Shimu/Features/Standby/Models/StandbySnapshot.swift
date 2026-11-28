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

    struct ExternalDisplayState: Codable, Equatable, Sendable {
        var displayID: CGDirectDisplayID
        /// Raw DDC brightness before standby.
        var brightness: UInt16
    }

    var builtInDisplay: BuiltInDisplayState?
    var disabledDisplayIDs: [CGDirectDisplayID]
    /// External monitors dimmed over DDC by the dim-all mode.
    var dimmedExternalDisplays: [ExternalDisplayState] = []

    var disabledDisplayIdentities: [ExternalDisplayIdentity] = []

    var isEmpty: Bool {
        builtInDisplay == nil && disabledDisplayIDs.isEmpty && dimmedExternalDisplays.isEmpty
    }
}

extension StandbySnapshot {
    private enum CodingKeys: String, CodingKey {
        case builtInDisplay
        case disabledDisplayIDs
        case dimmedExternalDisplays
        case disabledDisplayIdentities
    }

    /// Snapshots saved before the dim-all mode have no `dimmedExternalDisplays`.
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        builtInDisplay = try container.decodeIfPresent(BuiltInDisplayState.self, forKey: .builtInDisplay)
        disabledDisplayIDs = try container.decode([CGDirectDisplayID].self, forKey: .disabledDisplayIDs)
        disabledDisplayIdentities = try container.decodeIfPresent(
            [ExternalDisplayIdentity].self, forKey: .disabledDisplayIdentities
        ) ?? []
        dimmedExternalDisplays = try container.decodeIfPresent(
            [ExternalDisplayState].self,
            forKey: .dimmedExternalDisplays
        ) ?? []
    }
}
