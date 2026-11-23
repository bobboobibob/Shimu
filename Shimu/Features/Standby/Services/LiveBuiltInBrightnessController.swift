import CoreGraphics

/// Controls the built-in display through the private DisplayServices framework; macOS has no public
/// brightness API. Every call degrades to "unavailable" if the symbols disappear in a macOS update.
struct LiveBuiltInBrightnessController: BuiltInBrightnessControlling {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias HasAutoBrightness = @convention(c) (CGDirectDisplayID) -> Bool
    private typealias GetAutoBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Bool>) -> Int32
    private typealias SetAutoBrightness = @convention(c) (CGDirectDisplayID, Bool) -> Int32

    private static let frameworkPath =
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"

    func builtInDisplayID() -> CGDirectDisplayID? {
        DisplayList.online().first { CGDisplayIsBuiltin($0) != 0 }
    }

    func brightness(of displayID: CGDirectDisplayID) -> Float? {
        guard let getBrightness = symbol("DisplayServicesGetBrightness", as: GetBrightness.self) else {
            return nil
        }
        var value: Float = -1
        guard getBrightness(displayID, &value) == 0, (0...1).contains(value) else { return nil }
        return value
    }

    func setBrightness(_ brightness: Float, of displayID: CGDirectDisplayID) -> Bool {
        guard let setBrightness = symbol("DisplayServicesSetBrightness", as: SetBrightness.self) else {
            return false
        }
        return setBrightness(displayID, min(max(brightness, 0), 1)) == 0
    }

    func isAutoBrightnessEnabled(of displayID: CGDirectDisplayID) -> Bool? {
        guard let hasAutoBrightness = symbol(
                  "DisplayServicesHasAmbientLightCompensation",
                  as: HasAutoBrightness.self
              ),
              hasAutoBrightness(displayID),
              let getAutoBrightness = symbol(
                  "DisplayServicesAmbientLightCompensationEnabled",
                  as: GetAutoBrightness.self
              ) else {
            return nil
        }
        var isEnabled = false
        guard getAutoBrightness(displayID, &isEnabled) == 0 else { return nil }
        return isEnabled
    }

    func setAutoBrightnessEnabled(_ isEnabled: Bool, of displayID: CGDirectDisplayID) -> Bool {
        guard let setAutoBrightness = symbol(
            "DisplayServicesEnableAmbientLightCompensation",
            as: SetAutoBrightness.self
        ) else {
            return false
        }
        return setAutoBrightness(displayID, isEnabled) == 0
    }

    private func symbol<Function>(_ name: String, as type: Function.Type) -> Function? {
        PrivateFrameworkSymbol.load(name, from: Self.frameworkPath, as: type)
    }
}
