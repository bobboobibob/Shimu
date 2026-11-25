import CoreGraphics

struct LiveExternalBrightnessController: ExternalBrightnessControlling {
    func brightness(of displayID: CGDirectDisplayID) async -> UInt16? {
        await DDCBrightnessWorker.readBrightness(of: displayID)?.current
    }

    func setBrightness(_ value: UInt16, of displayID: CGDirectDisplayID) async -> Bool {
        await DDCBrightnessWorker.writeBrightness(value, of: displayID)
    }
}
