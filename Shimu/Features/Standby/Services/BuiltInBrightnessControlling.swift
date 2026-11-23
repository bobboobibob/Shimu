import CoreGraphics

@MainActor
protocol BuiltInBrightnessControlling {
    func builtInDisplayID() -> CGDirectDisplayID?
    /// Brightness from 0 to 1, or nil when it cannot be read.
    func brightness(of displayID: CGDirectDisplayID) -> Float?
    func setBrightness(_ brightness: Float, of displayID: CGDirectDisplayID) -> Bool
    /// nil when the display has no ambient light sensor or the state cannot be read.
    func isAutoBrightnessEnabled(of displayID: CGDirectDisplayID) -> Bool?
    func setAutoBrightnessEnabled(_ isEnabled: Bool, of displayID: CGDirectDisplayID) -> Bool
}
