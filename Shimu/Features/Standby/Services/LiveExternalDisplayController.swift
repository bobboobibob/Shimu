import CoreGraphics

struct LiveExternalDisplayController: ExternalDisplayControlling {
    func activeExternalDisplayIDs() -> [CGDirectDisplayID] {
        DisplayList.active().filter { CGDisplayIsBuiltin($0) == 0 }
    }

    func disableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        await DisplayConfigurationWorker.setEnabled(false, for: displayIDs)
    }

    func displayIdentities(for displayIDs: [CGDirectDisplayID]) -> [ExternalDisplayIdentity] {
        displayIDs.map { id in
            ExternalDisplayIdentity(displayID: id, vendorNumber: CGDisplayVendorNumber(id),
                                    modelNumber: CGDisplayModelNumber(id), serialNumber: CGDisplaySerialNumber(id))
        }
    }

    func enableDisplays(_ displayIDs: [CGDirectDisplayID], matching identities: [ExternalDisplayIdentity]) async -> [CGDirectDisplayID] {
        let online = displayIdentities(for: DisplayList.online())
        let directIDs = displayIDs.filter { id in
            guard let current = online.first(where: { $0.displayID == id }) else { return true }
            return CGDisplayIsBuiltin(id) == 0 && !identities.contains {
                $0.displayID == id && $0.conflicts(with: current)
            }
        }
        let activeBefore = Set(DisplayList.active())
        let enabledIDs = await DisplayConfigurationWorker.setEnabled(true, for: directIDs.filter { !activeBefore.contains($0) })
        let active = Set(DisplayList.active())
        let restoredDirectly = Set(enabledIDs).union(active.intersection(directIDs))

        // macOS can also bring a monitor back by itself under its new ID. Match against the
        // entire online inventory so a second, identical inactive monitor stays ambiguous.
        let externals = displayIdentities(for: DisplayList.online().filter { CGDisplayIsBuiltin($0) == 0 })
        let known = ExternalDisplayIdentityMatcher.fallbackDisplayIDs(
            forUnrestoredIDs: identities.map(\.displayID), recordedIdentities: identities,
            inactiveOnlineExternals: externals
        )
        let remaining = displayIDs.filter { id in
            !restoredDirectly.contains(id) && !(known[id].map(active.contains) ?? false)
        }
        guard !remaining.isEmpty else { return [] }

        let inactive = externals.filter { !active.contains($0.displayID) }
        let replacements = ExternalDisplayIdentityMatcher.fallbackDisplayIDs(
            forUnrestoredIDs: remaining, recordedIdentities: identities,
            inactiveOnlineExternals: inactive
        )
        guard !replacements.isEmpty else { return remaining }
        let changed = await DisplayConfigurationWorker.setEnabled(true, for: Array(replacements.values))
        let restored = Set(changed).union(DisplayList.active())
        return remaining.filter { original in
            !(replacements[original].map(restored.contains) ?? false)
        }
    }
}

/// Enables or disables displays through SkyLight's private `SLSConfigureDisplayEnabled`, the same call
/// display utilities use to "disconnect" a monitor without unplugging it.
nonisolated enum DisplayConfigurationWorker {
    private typealias ConfigureDisplayEnabled = @convention(c) (
        CGDisplayConfigRef?, CGDirectDisplayID, Bool
    ) -> Int32

    private static let frameworkPath = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    /// Returns the displays whose state changed. Each display gets its own transaction so one failure
    /// does not cancel the others. Reconfiguration can take a second, so it runs off the main actor.
    @concurrent
    static func setEnabled(_ isEnabled: Bool, for displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        guard let configure = PrivateFrameworkSymbol.load(
            "SLSConfigureDisplayEnabled",
            from: frameworkPath,
            as: ConfigureDisplayEnabled.self
        ) else {
            return []
        }

        var changedIDs: [CGDirectDisplayID] = []
        for displayID in displayIDs {
            if !isEnabled && !DisplayList.active().contains(where: { CGDisplayIsBuiltin($0) != 0 }) { break }
            var configuration: CGDisplayConfigRef?
            guard CGBeginDisplayConfiguration(&configuration) == .success, let configuration else { continue }
            guard configure(configuration, displayID, isEnabled) == 0 else {
                CGCancelDisplayConfiguration(configuration)
                continue
            }
            // S0 verified app-scoped disconnect and session-scoped explicit restoration.
            let option: CGConfigureOption = isEnabled ? .forSession : .forAppOnly
            if CGCompleteDisplayConfiguration(configuration, option) == .success {
                changedIDs.append(displayID)
            }
        }
        return changedIDs
    }
}
