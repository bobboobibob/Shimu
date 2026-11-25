import CoreGraphics
import Foundation
import IOKit

/// Reads and writes an external monitor's own backlight over DDC/CI, the way display utilities do on
/// Apple silicon. macOS has no public API for this; the IOAVService calls are private IOKit exports, so
/// every call degrades to "unavailable" if they disappear in a macOS update.
nonisolated enum DDCBrightnessWorker {
    struct Reading: Equatable, Sendable {
        var current: UInt16
        var maximum: UInt16
    }

    private typealias CreateService = @convention(c) (CFAllocator?, io_service_t) -> UnsafeMutableRawPointer?
    private typealias TransferI2C = @convention(c) (
        UnsafeMutableRawPointer, UInt32, UInt32, UnsafeMutableRawPointer, UInt32
    ) -> IOReturn

    private static let frameworkPath = "/System/Library/Frameworks/IOKit.framework/IOKit"
    private static let chipAddress: UInt32 = 0x37
    private static let dataAddress: UInt32 = 0x51
    private static let brightnessCode: UInt8 = 0x10
    private static let writeCycles = 2
    private static let attempts = 4

    /// nil when the monitor cannot be matched or does not answer over DDC.
    @concurrent
    static func readBrightness(of displayID: CGDirectDisplayID) async -> Reading? {
        guard let read = symbol("IOAVServiceReadI2C"),
              let service = avService(for: displayID) else {
            return nil
        }
        defer { Unmanaged<AnyObject>.fromOpaque(service).release() }

        var request = packet([brightnessCode], checksumSeed: 0x6E)
        for _ in 0..<attempts {
            guard write(&request, to: service) else {
                pause(milliseconds: 20)
                continue
            }
            pause(milliseconds: 50)
            var reply = [UInt8](repeating: 0, count: 11)
            let status = reply.withUnsafeMutableBytes { buffer in
                read(service, chipAddress, dataAddress, buffer.baseAddress!, UInt32(buffer.count))
            }
            if status == kIOReturnSuccess, let reading = parse(reply) {
                return reading
            }
            pause(milliseconds: 20)
        }
        return nil
    }

    /// Returns false when the monitor cannot be matched or the write was refused.
    @concurrent
    static func writeBrightness(_ value: UInt16, of displayID: CGDirectDisplayID) async -> Bool {
        guard let service = avService(for: displayID) else { return false }
        defer { Unmanaged<AnyObject>.fromOpaque(service).release() }

        var request = packet(
            [brightnessCode, UInt8(value >> 8), UInt8(value & 0xFF)],
            checksumSeed: 0x6E ^ 0x51
        )
        for _ in 0..<attempts {
            if write(&request, to: service) {
                return true
            }
            pause(milliseconds: 20)
        }
        return false
    }

    // MARK: - DDC packets

    /// Length byte, opcode (1 = get, 3 = set, which equals the payload count), payload, checksum.
    private static func packet(_ payload: [UInt8], checksumSeed: UInt8) -> [UInt8] {
        let body = [UInt8(0x80 | (payload.count + 1)), UInt8(payload.count)] + payload
        return body + [body.reduce(checksumSeed, ^)]
    }

    /// Reply layout: source, length, opcode, result, code, type, max high, max low, current high, current low,
    /// checksum.
    private static func parse(_ reply: [UInt8]) -> Reading? {
        guard reply.count == 11,
              reply.dropLast().reduce(UInt8(0x50), ^) == reply[10],
              reply[3] == 0,
              reply[4] == brightnessCode else {
            return nil
        }
        let maximum = UInt16(reply[6]) << 8 | UInt16(reply[7])
        let current = UInt16(reply[8]) << 8 | UInt16(reply[9])
        guard maximum > 0, current <= maximum else { return nil }
        return Reading(current: current, maximum: maximum)
    }

    /// Monitors drop single writes now and then, so each request goes out twice.
    private static func write(_ request: inout [UInt8], to service: UnsafeMutableRawPointer) -> Bool {
        guard let writeI2C = symbol("IOAVServiceWriteI2C") else { return false }
        var didWrite = false
        for _ in 0..<writeCycles {
            pause(milliseconds: 10)
            let status = request.withUnsafeMutableBytes { buffer in
                writeI2C(service, chipAddress, dataAddress, buffer.baseAddress!, UInt32(buffer.count))
            }
            didWrite = didWrite || status == kIOReturnSuccess
        }
        return didWrite
    }

    private static func pause(milliseconds: UInt32) {
        usleep(milliseconds * 1000)
    }

    // MARK: - Matching a display to its DDC service

    /// Each external `DCPAVServiceProxy` follows its framebuffer in the registry, and the framebuffer's
    /// EDID UUID starts with the vendor and model numbers CoreGraphics reports for the display.
    private static func avService(for displayID: CGDirectDisplayID) -> UnsafeMutableRawPointer? {
        guard let create = PrivateFrameworkSymbol.load(
            "IOAVServiceCreateWithService",
            from: frameworkPath,
            as: CreateService.self
        ) else {
            return nil
        }
        let candidates = externalServices()
        defer { candidates.forEach { IOObjectRelease($0.service) } }

        let prefix = String(format: "%04X%04X", CGDisplayVendorNumber(displayID), CGDisplayModelNumber(displayID))
        let matches = candidates.filter { $0.edidUUID?.uppercased().hasPrefix(prefix) == true }
        let externalCount = DisplayList.online().filter { CGDisplayIsBuiltin($0) == 0 }.count
        let match: io_service_t?
        if matches.count == 1 {
            match = matches[0].service
        } else if matches.isEmpty, candidates.count == 1, externalCount == 1 {
            match = candidates[0].service
        } else {
            // Two identical monitors cannot be told apart; leaving both alone beats dimming the wrong one.
            match = nil
        }
        guard let match else { return nil }
        return create(kCFAllocatorDefault, match)
    }

    private static func externalServices() -> [(edidUUID: String?, service: io_service_t)] {
        var iterator = io_iterator_t()
        guard IORegistryCreateIterator(
            kIOMainPortDefault,
            kIOServicePlane,
            IOOptionBits(kIORegistryIterateRecursively),
            &iterator
        ) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var services: [(edidUUID: String?, service: io_service_t)] = []
        var lastEDIDUUID: String?
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            let className = IOObjectCopyClass(entry).takeRetainedValue() as String
            switch className {
            case "IOMobileFramebufferShim", "AppleCLCD2":
                lastEDIDUUID = property("EDID UUID", of: entry)
            case "DCPAVServiceProxy" where property("Location", of: entry) == "External":
                services.append((lastEDIDUUID, entry))
                continue
            default:
                break
            }
            IOObjectRelease(entry)
        }
        return services
    }

    private static func property(_ key: String, of entry: io_registry_entry_t) -> String? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String
    }

    private static func symbol(_ name: String) -> TransferI2C? {
        PrivateFrameworkSymbol.load(name, from: frameworkPath, as: TransferI2C.self)
    }
}
