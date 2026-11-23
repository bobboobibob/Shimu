import CoreGraphics

#if DEBUG
@MainActor
final class BuiltInBrightnessControllingSpyingStub: BuiltInBrightnessControlling {
    var builtInDisplayIDToReturn: CGDirectDisplayID? = 1
    var brightnessToReturn: Float? = 0.5
    var isAutoBrightnessEnabledToReturn: Bool? = true
    var setBrightnessResultToReturn = true
    var setAutoBrightnessResultToReturn = true
    var eventLog: StandbyEventLog?
    private(set) var setBrightnessCalls: [Float] = []
    private(set) var setAutoBrightnessCalls: [Bool] = []

    func builtInDisplayID() -> CGDirectDisplayID? {
        builtInDisplayIDToReturn
    }

    func brightness(of displayID: CGDirectDisplayID) -> Float? {
        brightnessToReturn
    }

    func setBrightness(_ brightness: Float, of displayID: CGDirectDisplayID) -> Bool {
        setBrightnessCalls.append(brightness)
        eventLog?.record("brightness.set(\(brightness))")
        return setBrightnessResultToReturn
    }

    func isAutoBrightnessEnabled(of displayID: CGDirectDisplayID) -> Bool? {
        isAutoBrightnessEnabledToReturn
    }

    func setAutoBrightnessEnabled(_ isEnabled: Bool, of displayID: CGDirectDisplayID) -> Bool {
        setAutoBrightnessCalls.append(isEnabled)
        eventLog?.record("autoBrightness.set(\(isEnabled))")
        return setAutoBrightnessResultToReturn
    }
}
#endif
