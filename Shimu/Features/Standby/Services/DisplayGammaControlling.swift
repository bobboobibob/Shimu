import CoreGraphics

/// Darkens what a display shows on top of its backlight, the way MonitorControl dims below the monitor's
/// hardware minimum. Only the display output changes: screenshots and clicks are unaffected, and macOS puts
/// the original colors back when Shimu quits or crashes.
@MainActor
protocol DisplayGammaControlling {
    /// Scales the display's colors by `factor`. Calling it again re-applies the dimming if something else
    /// reset the colors, and does nothing otherwise.
    func dim(_ displayID: CGDirectDisplayID, by factor: Float) -> Bool
    func restore(_ displayID: CGDirectDisplayID)
    /// Tells display utilities that display colors changed, so they re-read the normal colors. MonitorControl
    /// samples its baseline about a second after each reconfiguration; if that happened while standby had the
    /// colors dimmed, it keeps treating the dimmed colors as full brightness until it samples again.
    func announceColorsRestored()
}
