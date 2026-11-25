import CoreGraphics

/// An external monitor's own backlight, in the monitor's raw DDC units.
@MainActor
protocol ExternalBrightnessControlling {
    /// nil when the monitor does not answer over DDC.
    func brightness(of displayID: CGDirectDisplayID) async -> UInt16?
    func setBrightness(_ value: UInt16, of displayID: CGDirectDisplayID) async -> Bool
}
