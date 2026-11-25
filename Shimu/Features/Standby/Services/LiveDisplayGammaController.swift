import CoreGraphics
import Foundation

@MainActor
final class LiveDisplayGammaController: DisplayGammaControlling {
    private struct Table {
        var red: [CGGammaValue]
        var green: [CGGammaValue]
        var blue: [CGGammaValue]

        var peak: CGGammaValue {
            max(red.max() ?? 0, green.max() ?? 0, blue.max() ?? 0)
        }

        func scaled(by factor: Float) -> Table {
            Table(red: red.map { $0 * factor }, green: green.map { $0 * factor }, blue: blue.map { $0 * factor })
        }
    }

    private struct Dimming {
        var original: Table
        var applied: Table
    }

    private static let capacity: UInt32 = 256
    /// The value of ColorSync's `kColorSyncDisplayDeviceProfilesNotification`, which macOS posts when a
    /// display's color profile changes. The C global is not concurrency-safe to read, so it is spelled out.
    private static let displayProfileNotification = Notification.Name("com.apple.ColorSync.DisplayProfileNotification")
    private var dimmings: [CGDirectDisplayID: Dimming] = [:]

    func dim(_ displayID: CGDirectDisplayID, by factor: Float) -> Bool {
        guard let current = Self.table(of: displayID) else { return false }
        // Still dimmed, or replaced by colors no brighter than ours (a display utility may have copied our
        // table as its own default): keep the original we know and make sure our dimming is applied.
        if let dimming = dimmings[displayID], current.peak <= dimming.applied.peak + 0.02 {
            if abs(current.peak - dimming.applied.peak) <= 0.02 {
                return true
            }
            return Self.apply(dimming.applied, to: displayID)
        }
        // First dimming, or macOS or a display utility restored brighter colors: those become the original.
        let dimming = Dimming(original: current, applied: current.scaled(by: factor))
        guard Self.apply(dimming.applied, to: displayID) else { return false }
        dimmings[displayID] = dimming
        return true
    }

    func restore(_ displayID: CGDirectDisplayID) {
        guard let dimming = dimmings.removeValue(forKey: displayID) else { return }
        _ = Self.apply(dimming.original, to: displayID)
    }

    func announceColorsRestored() {
        // MonitorControl answers it by clearing its own dimming and, a second later, sampling the colors again.
        DistributedNotificationCenter.default().postNotificationName(
            Self.displayProfileNotification,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }

    private static func table(of displayID: CGDirectDisplayID) -> Table? {
        var red = [CGGammaValue](repeating: 0, count: Int(capacity))
        var green = red
        var blue = red
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(displayID, capacity, &red, &green, &blue, &count) == .success,
              count > 0 else {
            return nil
        }
        let length = Int(count)
        return Table(red: Array(red.prefix(length)), green: Array(green.prefix(length)), blue: Array(blue.prefix(length)))
    }

    private static func apply(_ table: Table, to displayID: CGDirectDisplayID) -> Bool {
        CGSetDisplayTransferByTable(
            displayID,
            UInt32(table.red.count),
            table.red,
            table.green,
            table.blue
        ) == .success
    }
}
