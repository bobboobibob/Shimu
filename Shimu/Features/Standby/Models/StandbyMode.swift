import Foundation

nonisolated enum StandbyMode: String, CaseIterable, Identifiable, Sendable {
    /// Dims the built-in display and disconnects external displays. Needs the lid open.
    case disconnectExternal
    /// Dims every display that is on, and any display that turns on later, such as when the lid opens.
    case dimAll

    var id: Self { self }
}
