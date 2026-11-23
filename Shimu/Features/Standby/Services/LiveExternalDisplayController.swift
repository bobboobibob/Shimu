import CoreGraphics

struct LiveExternalDisplayController: ExternalDisplayControlling {
    func activeExternalDisplayIDs() -> [CGDirectDisplayID] {
        DisplayList.active().filter { CGDisplayIsBuiltin($0) == 0 }
    }

    func disableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        await DisplayConfigurationWorker.setEnabled(false, for: displayIDs)
    }

    func enableDisplays(_ displayIDs: [CGDirectDisplayID]) async -> [CGDirectDisplayID] {
        // Re-enabling an already active display can fail even though it is usable.
        let activeIDs = Set(DisplayList.active())
        let disabledIDs = displayIDs.filter { !activeIDs.contains($0) }
        guard !disabledIDs.isEmpty else { return [] }
        let enabledIDs = await DisplayConfigurationWorker.setEnabled(true, for: disabledIDs)
        return disabledIDs.filter { !enabledIDs.contains($0) }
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
