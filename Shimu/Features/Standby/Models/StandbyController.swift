import CoreGraphics
import Foundation
import Observation

/// Puts the Mac into a low-power state that keeps AI agents working, and undoes it exactly.
@Observable
@MainActor
final class StandbyController {
    /// Built-in display brightness during standby. S0 measured this level for unattended use.
    static let dimmedBrightness: Float = 0

    private(set) var state: StandbyState = .inactive
    /// True while pressing Esc three times ends standby.
    private(set) var isExitShortcutEnabled = false
    var presentedIssue: StandbyIssue?
    var isPresentingIssue: Bool {
        get { presentedIssue != nil }
        set {
            if !newValue {
                presentedIssue = nil
            }
        }
    }

    @ObservationIgnored private let power: any SystemPowerControlling
    @ObservationIgnored private let brightness: any BuiltInBrightnessControlling
    @ObservationIgnored private let externalDisplays: any ExternalDisplayControlling
    @ObservationIgnored private let snapshotStore: any StandbySnapshotStoring
    @ObservationIgnored private let exitShortcut: any StandbyExitShortcutMonitoring
    @ObservationIgnored private var activeSnapshot: StandbySnapshot?
    @ObservationIgnored private var shortcutExitTask: Task<Void, Never>?

    init(
        power: any SystemPowerControlling,
        brightness: any BuiltInBrightnessControlling,
        externalDisplays: any ExternalDisplayControlling,
        snapshotStore: any StandbySnapshotStoring,
        exitShortcut: any StandbyExitShortcutMonitoring
    ) {
        self.power = power
        self.brightness = brightness
        self.externalDisplays = externalDisplays
        self.snapshotStore = snapshotStore
        self.exitShortcut = exitShortcut
    }

    /// Whether macOS allows the Esc shortcut; read it right before starting standby.
    var isExitShortcutAuthorized: Bool {
        exitShortcut.isAuthorized
    }

    static func live() -> StandbyController {
        #if DEBUG
        if ShimuUITestConfiguration.isEnabled {
            return uiTestController()
        }
        #endif

        return StandbyController(
            power: LiveSystemPowerController(),
            brightness: LiveBuiltInBrightnessController(),
            externalDisplays: LiveExternalDisplayController(),
            snapshotStore: StandbySnapshotStore(),
            exitShortcut: LiveStandbyExitShortcutMonitor()
        )
    }

    #if DEBUG
    /// UI tests must never dim or disconnect the real displays.
    private static func uiTestController() -> StandbyController {
        StandbyController(
            power: SystemPowerControllingSpyingStub(),
            brightness: BuiltInBrightnessControllingSpyingStub(),
            externalDisplays: ExternalDisplayControllingSpyingStub(),
            snapshotStore: StandbySnapshotStoringSpyingStub(),
            exitShortcut: StandbyExitShortcutMonitoringSpyingStub()
        )
    }
    #endif

    /// Dims the built-in display, disconnects external displays and keeps the Mac awake and unlocked.
    func enter() async {
        guard state == .inactive else { return }
        // A previous incomplete exit still owns the only copy of the original display settings.
        guard snapshotStore.load() == nil else {
            presentedIssue = .restoreIncomplete
            return
        }
        presentedIssue = nil
        state = .entering
        await dimDisplays()
    }

    func exit() async {
        guard state == .active else { return }
        state = .exiting
        exitShortcut.stop()
        isExitShortcutEnabled = false
        await finishRestoring(activeSnapshot)
    }

    func requestExitShortcutAuthorization() {
        exitShortcut.requestAuthorization()
    }

    #if DEBUG
    func waitForPendingShortcutExit() async {
        await shortcutExitTask?.value
    }
    #endif

    /// Undoes a standby session that ended without `exit()`, such as a crash or a forced quit.
    /// It retries once; a second failure is reported and the snapshot is dropped.
    func recoverIfNeeded() async {
        guard state == .inactive, let snapshot = snapshotStore.load() else { return }
        state = .exiting
        let remaining = await restore(snapshot)
        snapshotStore.clear()
        state = .inactive
        if remaining != nil {
            presentedIssue = .restoreIncomplete
        }
    }

    private func dimDisplays() async {
        var builtInState: StandbySnapshot.BuiltInDisplayState?
        let builtInID = brightness.builtInDisplayID()
        if let builtInID, let currentBrightness = brightness.brightness(of: builtInID) {
            builtInState = StandbySnapshot.BuiltInDisplayState(
                displayID: builtInID,
                brightness: currentBrightness,
                isAutoBrightnessEnabled: brightness.isAutoBrightnessEnabled(of: builtInID)
            )
        }
        // Without a built-in display, disabling the external ones would leave no screen at all.
        let externalIDs = builtInID == nil ? [] : externalDisplays.activeExternalDisplayIDs()
        var snapshot = StandbySnapshot(
            builtInDisplay: builtInState,
            disabledDisplayIDs: externalIDs
        )
        // Saved before anything changes, so the next launch can undo a crash halfway through.
        snapshotStore.save(snapshot)
        power.holdAwake()

        var isDimmed = false
        if let builtInState {
            let didDisableAutoBrightness = builtInState.isAutoBrightnessEnabled == true
                && brightness.setAutoBrightnessEnabled(false, of: builtInState.displayID)
            isDimmed = brightness.setBrightness(Self.dimmedBrightness, of: builtInState.displayID)
            if !isDimmed && !didDisableAutoBrightness {
                snapshot.builtInDisplay = nil
            }
        }
        let disabledIDs = externalIDs.isEmpty ? [] : await externalDisplays.disableDisplays(externalIDs)
        snapshot.disabledDisplayIDs = disabledIDs

        guard isDimmed || !disabledIDs.isEmpty else {
            await finishRestoring(snapshot)
            presentedIssue = presentedIssue ?? .nothingToReduce
            return
        }
        snapshotStore.save(snapshot)
        activeSnapshot = snapshot
        state = .active
        isExitShortcutEnabled = exitShortcut.start { [weak self] in
            self?.exitFromShortcut()
        }
        if !isDimmed {
            presentedIssue = .brightnessUnchanged
        } else if disabledIDs.count < externalIDs.count {
            presentedIssue = .externalDisplaysStillOn
        } else if !isExitShortcutEnabled {
            presentedIssue = .exitShortcutUnavailable
        }
    }

    private func exitFromShortcut() {
        guard state == .active else { return }
        shortcutExitTask = Task { [weak self] in
            await self?.exit()
        }
    }

    /// Restores `snapshot`, releases the awake hold and leaves standby. Anything that could not be
    /// restored stays in the store for `recoverIfNeeded()` on the next launch.
    private func finishRestoring(_ snapshot: StandbySnapshot?) async {
        let remaining = await restore(snapshot)
        power.releaseAwake()
        activeSnapshot = nil
        state = .inactive
        if let remaining {
            snapshotStore.save(remaining)
            presentedIssue = .restoreIncomplete
        } else {
            snapshotStore.clear()
        }
    }

    /// Displays come back first so windows return before brightness changes. Returns what is still
    /// not restored, or nil when everything is back.
    private func restore(_ snapshot: StandbySnapshot?) async -> StandbySnapshot? {
        guard var remaining = snapshot else { return nil }
        if !remaining.disabledDisplayIDs.isEmpty {
            remaining.disabledDisplayIDs = await externalDisplays.enableDisplays(remaining.disabledDisplayIDs)
        }
        if let builtIn = remaining.builtInDisplay {
            let isBrightnessRestored = brightness.setBrightness(builtIn.brightness, of: builtIn.displayID)
            let isAutoBrightnessRestored = builtIn.isAutoBrightnessEnabled != true
                || brightness.setAutoBrightnessEnabled(true, of: builtIn.displayID)
            if isBrightnessRestored && isAutoBrightnessRestored {
                remaining.builtInDisplay = nil
            }
        }
        return remaining.isEmpty ? nil : remaining
    }
}
