import Foundation

#if DEBUG
/// Records the order of system calls across the standby stubs.
@MainActor
final class StandbyEventLog {
    private(set) var events: [String] = []

    func record(_ event: String) {
        events.append(event)
    }
}
#endif
