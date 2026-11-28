import CoreGraphics

nonisolated enum ExternalDisplayIdentityMatcher {
    /// Resolves changed IDs without assigning one monitor to multiple recorded displays.
    static func fallbackDisplayIDs(
        forUnrestoredIDs unrestoredIDs: [CGDirectDisplayID],
        recordedIdentities: [ExternalDisplayIdentity],
        inactiveOnlineExternals candidates: [ExternalDisplayIdentity]
    ) -> [CGDirectDisplayID: CGDirectDisplayID] {
        let recorded = recordedIdentities.filter { unrestoredIDs.contains($0.displayID) }
        var available = candidates
        var result: [CGDirectDisplayID: CGDirectDisplayID] = [:]

        for identity in recorded.sorted(by: { $0.serialNumber > $1.serialNumber }) {
            let matches = available.filter { candidate in
                guard candidate.vendorNumber == identity.vendorNumber,
                      candidate.modelNumber == identity.modelNumber else { return false }
                if identity.serialNumber != 0 { return candidate.serialNumber == identity.serialNumber }
                return identity.vendorNumber != 0 && identity.modelNumber != 0
            }
            guard matches.count == 1, let match = matches.first else { continue }
            // Two indistinguishable saved monitors cannot claim a single returning monitor.
            let peers = recorded.filter {
                $0.vendorNumber == identity.vendorNumber && $0.modelNumber == identity.modelNumber &&
                    $0.serialNumber == identity.serialNumber
            }
            guard peers.count == 1 else { continue }
            result[identity.displayID] = match.displayID
            available.removeAll { $0.displayID == match.displayID }
        }

        let remaining = unrestoredIDs.filter { result[$0] == nil }
        if remaining.count == 1, let id = remaining.first,
           !recorded.contains(where: { $0.displayID == id }),
           available.count == 1, let only = available.first {
            result[id] = only.displayID
        }
        return result
    }
}
