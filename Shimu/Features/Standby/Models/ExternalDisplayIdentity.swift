import CoreGraphics

/// Identifies an external display when its CoreGraphics ID changes across sleep.
nonisolated struct ExternalDisplayIdentity: Codable, Hashable, Sendable {
    var displayID: CGDirectDisplayID
    var vendorNumber: UInt32
    var modelNumber: UInt32
    var serialNumber: UInt32

    /// A re-enumerated ID may now belong to a different monitor. Zero means unreported.
    func conflicts(with other: Self) -> Bool {
        func differs(_ lhs: UInt32, _ rhs: UInt32) -> Bool {
            lhs != 0 && rhs != 0 && lhs != rhs
        }
        return differs(vendorNumber, other.vendorNumber) || differs(modelNumber, other.modelNumber)
            || differs(serialNumber, other.serialNumber)
    }
}
