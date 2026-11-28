import CoreGraphics

/// Identifies an external display when its CoreGraphics ID changes across sleep.
nonisolated struct ExternalDisplayIdentity: Codable, Hashable, Sendable {
    var displayID: CGDirectDisplayID
    var vendorNumber: UInt32
    var modelNumber: UInt32
    var serialNumber: UInt32
}
