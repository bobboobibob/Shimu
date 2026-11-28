import CoreGraphics
import Foundation
import Observation

/// Puts the Mac into a low-power state that keeps AI agents working, and undoes it exactly.
@Observable
@MainActor
final class StandbyController {
    /// Built-in display brightness during standby. S0 measured this level for unattended use.
    static let dimmedBrightness: Float = 0
    /// External monitor backlight during dim-all standby, in raw DDC units.
    static let dimmedExternalBrightness: UInt16 = 0
    /// Extra dimming of an external display's colors below its lowest backlight. Matches MonitorControl's
    /// darkest combined brightness, which scales the colors to 15%.
    static let externalColorDimming: Float = 0.15

    /// 显示器恢复流程结束后，通知等待退出值守的定时任务。
    @ObservationIgnored var onDidExit: (@MainActor () -> Void)?
    private(set) var state: StandbyState = .inactive
    /// The mode of the running session; nil while inactive.
    private(set) var mode: StandbyMode?
    /// True while pressing Esc three times ends standby.
    private(set) var isExitShortcutEnabled = false
    /// False while the lid is closed; disconnecting external displays would then leave no screen.
    private(set) var isBuiltInDisplayActive = true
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
    @ObservationIgnored private let externalBrightness: any ExternalBrightnessControlling
    @ObservationIgnored private let gamma: any DisplayGammaControlling
    @ObservationIgnored private let displayChanges: any DisplayChangeMonitoring
    @ObservationIgnored private let snapshotStore: any StandbySnapshotStoring
    @ObservationIgnored private let exitShortcut: any StandbyExitShortcutMonitoring
    @ObservationIgnored private let sessionMonitor: any StandbySessionMonitoring
    @ObservationIgnored private let wakeRestoreRetryDelays: [Duration]
    @ObservationIgnored private var autoExitTask: Task<Void, Never>?
    @ObservationIgnored private var pendingRestoreTask: Task<Void, Never>?
    @ObservationIgnored private var enteringDisconnect = false
    @ObservationIgnored private var entryInterrupted = false
    /// A wake can arrive while a sleep-triggered display transaction is still in flight.
    @ObservationIgnored private var retryAfterExit = false

    /// A display that just turned on needs a moment before it accepts brightness changes.
    @ObservationIgnored private let displayChangeSettleDelay: Duration
    /// MonitorControl and macOS reset display colors on every reconfiguration, so dim-all standby checks often.
    @ObservationIgnored private let colorDimmingCheckInterval: Duration
    /// How long dim-all standby keeps re-dimming quickly after a display change, while macOS and display
    /// utilities are still resetting brightness and colors.
    @ObservationIgnored private let displayChangeBurstDuration: Duration
    private static let displayChangeBurstInterval: Duration = .milliseconds(100)
    @ObservationIgnored private var activeSnapshot: StandbySnapshot?
    @ObservationIgnored private var shortcutExitTask: Task<Void, Never>?
    @ObservationIgnored private var displayChangeTask: Task<Void, Never>?
    @ObservationIgnored private var colorDimmingTask: Task<Void, Never>?
    @ObservationIgnored private var displayChangeBurstTask: Task<Void, Never>?
    /// Displays whose colors are dimmed. Not saved: macOS restores the colors if Shimu crashes.
    @ObservationIgnored private var colorDimmedDisplayIDs: Set<CGDirectDisplayID> = []

    init(
        power: any SystemPowerControlling,
        brightness: any BuiltInBrightnessControlling,
        externalDisplays: any ExternalDisplayControlling,
        externalBrightness: any ExternalBrightnessControlling,
        gamma: any DisplayGammaControlling,
        displayChanges: any DisplayChangeMonitoring,
        snapshotStore: any StandbySnapshotStoring,
        exitShortcut: any StandbyExitShortcutMonitoring,
        sessionMonitor: any StandbySessionMonitoring = LiveStandbySessionMonitor(),
        wakeRestoreRetryDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4)],
        displayChangeSettleDelay: Duration = .seconds(1),
        colorDimmingCheckInterval: Duration = .seconds(2),
        displayChangeBurstDuration: Duration = .seconds(3)
    ) {
        self.sessionMonitor = sessionMonitor
        self.wakeRestoreRetryDelays = wakeRestoreRetryDelays.isEmpty ? [.zero] : wakeRestoreRetryDelays
        self.power = power
        self.brightness = brightness
        self.externalDisplays = externalDisplays
        self.externalBrightness = externalBrightness
        self.gamma = gamma
        self.displayChanges = displayChanges
        self.snapshotStore = snapshotStore
        self.exitShortcut = exitShortcut
        self.displayChangeSettleDelay = displayChangeSettleDelay
        self.colorDimmingCheckInterval = colorDimmingCheckInterval
        self.displayChangeBurstDuration = displayChangeBurstDuration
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
            externalBrightness: LiveExternalBrightnessController(),
            gamma: LiveDisplayGammaController(),
            displayChanges: LiveDisplayChangeMonitor(),
            snapshotStore: StandbySnapshotStore(),
            exitShortcut: LiveStandbyExitShortcutMonitor(),
            sessionMonitor: LiveStandbySessionMonitor()
        )
    }

    #if DEBUG
    /// UI tests must never dim or disconnect the real displays.
    private static func uiTestController() -> StandbyController {
        StandbyController(
            power: SystemPowerControllingSpyingStub(),
            brightness: BuiltInBrightnessControllingSpyingStub(),
            externalDisplays: ExternalDisplayControllingSpyingStub(),
            externalBrightness: ExternalBrightnessControllingSpyingStub(),
            gamma: DisplayGammaControllingSpyingStub(),
            displayChanges: DisplayChangeMonitoringSpyingStub(),
            snapshotStore: StandbySnapshotStoringSpyingStub(),
            exitShortcut: StandbyExitShortcutMonitoringSpyingStub(),
            sessionMonitor: StandbySessionMonitoringSpyingStub()
        )
    }
    #endif

    isolated deinit {
        displayChanges.stop()
        sessionMonitor.stop()
        exitShortcut.stop()
        pendingRestoreTask?.cancel()
        autoExitTask?.cancel()
        shortcutExitTask?.cancel()
        displayChangeTask?.cancel()
        displayChangeBurstTask?.cancel()
        colorDimmingTask?.cancel()
    }

    /// Follows the lid and display connections for the life of the app.
    func startMonitoringDisplays() {
        refreshDisplayAvailability()
        sessionMonitor.start { [weak self] event in self?.handleSessionEvent(event) }
        displayChanges.start { [weak self] in
            self?.displaysDidChange()
        }
    }

    func enter(_ mode: StandbyMode) async {
        if state == .inactive, let autoExitTask { await autoExitTask.value }
        // An in-flight restore must persist its result before a new session takes its snapshot.
        if let pendingRestoreTask {
            pendingRestoreTask.cancel()
            await pendingRestoreTask.value
        }
        guard state == .inactive else { return }
        presentedIssue = nil
        state = .entering
        enteringDisconnect = mode == .disconnectExternal
        entryInterrupted = false
        retryAfterExit = false
        defer {
            enteringDisconnect = false
            entryInterrupted = false
        }

        var base = StandbySnapshot(builtInDisplay: nil, disabledDisplayIDs: [])
        if let leftover = snapshotStore.load() {
            // A previous session still owns the only copy of some original settings. Whatever belongs to a
            // display that is off right now carries over, so this session restores it later.
            if let remaining = await restore(leftover) {
                snapshotStore.save(remaining)
                guard !hasFailures(remaining) else {
                    state = .inactive
                    presentedIssue = .restoreIncomplete
                    return
                }
                base = remaining
            } else {
                snapshotStore.clear()
            }
        }

        switch mode {
        case .disconnectExternal:
            await disconnectExternalDisplays(from: base)
        case .dimAll:
            await dimAllDisplays(from: base)
        }
    }

    func exit() async {
        await performExit(suppressRestoreIssue: false)
    }

    private func performExit(suppressRestoreIssue: Bool) async {
        guard state == .active else { return }
        state = .exiting
        exitShortcut.stop()
        isExitShortcutEnabled = false
        colorDimmingTask?.cancel()
        colorDimmingTask = nil
        displayChangeBurstTask?.cancel()
        displayChangeBurstTask = nil
        // A dimming pass already talking to a monitor must finish before its brightness is restored.
        displayChangeTask?.cancel()
        await displayChangeTask?.value
        await finishRestoring(activeSnapshot, suppressRestoreIssue: suppressRestoreIssue)
    }

    func requestExitShortcutAuthorization() {
        exitShortcut.requestAuthorization()
    }

    #if DEBUG
    func waitForPendingAutoExit() async {
        await autoExitTask?.value
    }

    func waitForPendingRestore() async {
        await pendingRestoreTask?.value
    }

    func waitForPendingShortcutExit() async {
        await shortcutExitTask?.value
    }

    func waitForPendingDisplayChange() async {
        await displayChangeTask?.value
        await pendingRestoreTask?.value
    }
    #endif

    /// Dims the colors again on every external display whose colors something else reset.
    func reapplyColorDimming() {
        guard state == .active, mode == .dimAll else { return }
        let activeIDs = Set(displayChanges.activeDisplayIDs())
        for displayID in colorDimmedDisplayIDs where activeIDs.contains(displayID) {
            _ = gamma.dim(displayID, by: Self.externalColorDimming)
        }
    }

    /// Undoes a standby session that ended without `exit()`, such as a crash or a forced quit.
    /// Settings of displays that are off stay pending until they turn on; anything else that fails
    /// again is reported and dropped.
    func recoverIfNeeded() async {
        guard state == .inactive, let snapshot = snapshotStore.load() else { return }
        state = .exiting
        let remaining = await restore(snapshot)
        // macOS restored the colors when Shimu quit, but a display utility may still hold the dimmed
        // colors as its baseline.
        gamma.announceColorsRestored()
        state = .inactive
        if let pending = remaining.flatMap(pendingPart) {
            snapshotStore.save(pending)
        } else {
            snapshotStore.clear()
        }
        if let remaining, hasFailures(remaining) {
            presentedIssue = .restoreIncomplete
        }
    }

    // MARK: - Disconnect external displays

    private func disconnectExternalDisplays(from base: StandbySnapshot) async {
        var builtInState: StandbySnapshot.BuiltInDisplayState?
        let activeIDs = displayChanges.activeDisplayIDs()
        let builtInID = brightness.builtInDisplayID().flatMap { activeIDs.contains($0) ? $0 : nil }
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
            builtInDisplay: builtInState ?? base.builtInDisplay,
            disabledDisplayIDs: externalIDs,
            dimmedExternalDisplays: base.dimmedExternalDisplays,
            disabledDisplayIdentities: externalDisplays.displayIdentities(for: externalIDs)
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
        snapshot.disabledDisplayIdentities.removeAll { !disabledIDs.contains($0.displayID) }

        if entryInterrupted || (builtInID != nil && !isBuiltInDisplayActive) {
            state = .exiting
            snapshotStore.save(snapshot)
            await finishRestoring(snapshot, suppressRestoreIssue: true)
            return
        }

        guard isDimmed || !disabledIDs.isEmpty else {
            await finishRestoring(snapshot)
            presentedIssue = presentedIssue ?? .nothingToReduce
            return
        }
        snapshotStore.save(snapshot)
        activeSnapshot = snapshot
        becomeActive(.disconnectExternal)
        if !isDimmed {
            presentedIssue = .brightnessUnchanged
        } else if disabledIDs.count < externalIDs.count {
            presentedIssue = .externalDisplaysStillOn
        } else if !isExitShortcutEnabled {
            presentedIssue = .exitShortcutUnavailable
        }
    }

    // MARK: - Dim every display

    private struct DimmingResult {
        var isBuiltInDimmed = false
        var dimmedExternalCount = 0
        var undimmedExternalIDs: [CGDirectDisplayID] = []

        var dimmedAnything: Bool { isBuiltInDimmed || dimmedExternalCount > 0 }
    }

    private func dimAllDisplays(from base: StandbySnapshot) async {
        activeSnapshot = base
        power.holdAwake()
        let result = await dimActiveDisplays()

        guard result.dimmedAnything else {
            await finishRestoring(activeSnapshot)
            presentedIssue = presentedIssue ?? .nothingToReduce
            return
        }
        becomeActive(.dimAll)
        startColorDimmingChecks()
        if !result.undimmedExternalIDs.isEmpty {
            presentedIssue = .externalBrightnessUnchanged
        } else if !isExitShortcutEnabled {
            presentedIssue = .exitShortcutUnavailable
        }
    }

    /// Records the original brightness of each display that is on and not yet recorded, then dims every
    /// display that is on. Runs at the start of dim-all standby and again after a display change.
    private func dimActiveDisplays() async -> DimmingResult {
        var result = DimmingResult()
        guard activeSnapshot != nil else { return result }
        let activeIDs = displayChanges.activeDisplayIDs()
        let builtInID = brightness.builtInDisplayID()

        // Recordings go straight into `activeSnapshot`: the quick re-dimming after a display change may
        // record the built-in display while this pass waits for a monitor.
        var didRecord = recordBuiltInDisplayIfNeeded(activeIDs: activeIDs)
        for displayID in activeIDs where displayID != builtInID && !isRecordedExternal(displayID) {
            // A monitor without DDC is still dimmed through its colors below.
            guard let currentBrightness = await externalBrightness.brightness(of: displayID) else {
                continue
            }
            guard isDimmingAllowed, !isRecordedExternal(displayID) else { continue }
            activeSnapshot?.dimmedExternalDisplays.append(
                StandbySnapshot.ExternalDisplayState(displayID: displayID, brightness: currentBrightness)
            )
            didRecord = true
        }
        // The session may have ended while a monitor was answering.
        guard isDimmingAllowed, let snapshot = activeSnapshot else { return result }
        if didRecord {
            // Saved before anything changes, so the next launch can undo a crash halfway through.
            snapshotStore.save(snapshot)
        }

        if let builtIn = snapshot.builtInDisplay, activeIDs.contains(builtIn.displayID) {
            if builtIn.isAutoBrightnessEnabled == true {
                _ = brightness.setAutoBrightnessEnabled(false, of: builtIn.displayID)
            }
            result.isBuiltInDimmed = brightness.setBrightness(Self.dimmedBrightness, of: builtIn.displayID)
        }
        for displayID in activeIDs where displayID != builtInID {
            guard isDimmingAllowed else { break }
            var isDimmed = false
            if snapshot.dimmedExternalDisplays.contains(where: { $0.displayID == displayID }) {
                isDimmed = await externalBrightness.setBrightness(Self.dimmedExternalBrightness, of: displayID)
                guard isDimmingAllowed else { break }
            }
            // The lowest backlight is still readable on most monitors; darken the colors as well.
            if dimColors(of: displayID) {
                isDimmed = true
            }
            if isDimmed {
                result.dimmedExternalCount += 1
            } else {
                result.undimmedExternalIDs.append(displayID)
            }
        }
        return result
    }

    /// Records the built-in display's original brightness the first time it is on during this session.
    /// Saves the snapshot and turns auto-brightness off right away. Returns true when it recorded.
    private func recordBuiltInDisplayIfNeeded(activeIDs: [CGDirectDisplayID]) -> Bool {
        guard activeSnapshot?.builtInDisplay == nil,
              let builtInID = brightness.builtInDisplayID(),
              activeIDs.contains(builtInID),
              let currentBrightness = brightness.brightness(of: builtInID) else {
            return false
        }
        let builtIn = StandbySnapshot.BuiltInDisplayState(
            displayID: builtInID,
            brightness: currentBrightness,
            isAutoBrightnessEnabled: brightness.isAutoBrightnessEnabled(of: builtInID)
        )
        activeSnapshot?.builtInDisplay = builtIn
        return true
    }

    private func isRecordedExternal(_ displayID: CGDirectDisplayID) -> Bool {
        activeSnapshot?.dimmedExternalDisplays.contains { $0.displayID == displayID } == true
    }

    private func dimColors(of displayID: CGDirectDisplayID) -> Bool {
        guard gamma.dim(displayID, by: Self.externalColorDimming) else { return false }
        colorDimmedDisplayIDs.insert(displayID)
        return true
    }

    /// Fast, local re-dimming for the seconds after a display change: the built-in display's brightness
    /// and every external display's colors. DDC is left to the slower pass, since each write takes tens
    /// of milliseconds on the monitor's bus.
    private func reapplyQuickDimming() {
        guard state == .active, mode == .dimAll else { return }
        let activeIDs = displayChanges.activeDisplayIDs()
        if recordBuiltInDisplayIfNeeded(activeIDs: activeIDs), let snapshot = activeSnapshot {
            // Saved before anything changes, so the next launch can undo a crash halfway through.
            snapshotStore.save(snapshot)
            if let builtIn = snapshot.builtInDisplay, builtIn.isAutoBrightnessEnabled == true {
                _ = brightness.setAutoBrightnessEnabled(false, of: builtIn.displayID)
            }
        }
        let builtInID = activeSnapshot?.builtInDisplay?.displayID
        if let builtInID, activeIDs.contains(builtInID),
           (brightness.brightness(of: builtInID) ?? 1) > Self.dimmedBrightness + 0.01 {
            _ = brightness.setBrightness(Self.dimmedBrightness, of: builtInID)
        }
        let builtInDisplayID = brightness.builtInDisplayID()
        for displayID in activeIDs where displayID != builtInDisplayID {
            _ = dimColors(of: displayID)
        }
    }

    private func startDisplayChangeBurst() {
        displayChangeBurstTask?.cancel()
        reapplyQuickDimming()
        displayChangeBurstTask = Task { [weak self, displayChangeBurstDuration] in
            let clock = ContinuousClock()
            let deadline = clock.now + displayChangeBurstDuration
            while clock.now < deadline {
                do {
                    try await Task.sleep(for: Self.displayChangeBurstInterval)
                } catch {
                    return
                }
                self?.reapplyQuickDimming()
            }
        }
    }

    private var isDimmingAllowed: Bool {
        state == .entering || (state == .active && mode == .dimAll)
    }

    // MARK: - Display changes

    private func handleSessionEvent(_ event: StandbySessionEvent) {
        let waking = event == .didWake || event == .screenDidUnlock
        if waking { refreshDisplayAvailability() }
        handleInterruption(waking: waking)
    }

    private func handleInterruption(waking: Bool) {
        switch state {
        case .entering where enteringDisconnect:
            entryInterrupted = true
            retryAfterExit = retryAfterExit || waking
        case .active where mode == .disconnectExternal:
            retryAfterExit = retryAfterExit || waking
            guard autoExitTask == nil else { return }
            autoExitTask = Task { [weak self] in
                guard let self else { return }
                await performExit(suppressRestoreIssue: true)
                autoExitTask = nil
            }
        case .exiting where waking && pendingRestoreTask == nil:
            retryAfterExit = true
        case .inactive where waking:
            scheduleWakeRestoreRetries()
        default:
            break
        }
    }

    private func displaysDidChange() {
        let wasOpen = isBuiltInDisplayActive
        refreshDisplayAvailability()
        if !isBuiltInDisplayActive {
            handleInterruption(waking: false)
        } else if !wasOpen {
            handleInterruption(waking: true)
        }
        if state == .inactive {
            if isBuiltInDisplayActive || snapshotStore.load()?.disabledDisplayIDs.isEmpty == true {
                scheduleWakeRestoreRetries()
            }
            return
        }
        guard state == .active, mode == .dimAll else { return }
        // Re-dim immediately and again while macOS is settling the display configuration.
        startDisplayChangeBurst()
        // Passes run one after another so two of them never record the same display.
        let previousTask = displayChangeTask
        previousTask?.cancel()
        displayChangeTask = Task { [weak self, displayChangeSettleDelay] in
            await previousTask?.value
            do {
                try await Task.sleep(for: displayChangeSettleDelay)
            } catch {
                return
            }
            await self?.applyDisplayChange()
        }
    }

    private func applyDisplayChange() async {
        guard state == .active, mode == .dimAll else { return }
        _ = await dimActiveDisplays()
    }

    /// Wake, unlock and display notifications share one bounded sequence of restore attempts.
    private func scheduleWakeRestoreRetries() {
        guard pendingRestoreTask == nil, snapshotStore.load() != nil else { return }
        pendingRestoreTask = Task { [weak self, wakeRestoreRetryDelays] in
            defer { self?.pendingRestoreTask = nil }
            for (index, delay) in wakeRestoreRetryDelays.enumerated() {
                do { try await Task.sleep(for: delay) } catch { return }
                guard !Task.isCancelled, let self, state == .inactive,
                      let pending = snapshotStore.load() else { return }
                state = .exiting
                let remaining = await restore(pending)
                state = .inactive
                guard let remaining else {
                    snapshotStore.clear()
                    if presentedIssue == .restoreIncomplete { presentedIssue = nil }
                    onDidExit?()
                    return
                }
                snapshotStore.save(remaining)
                guard !Task.isCancelled, hasFailures(remaining) else { return }
                if index == wakeRestoreRetryDelays.count - 1 { presentedIssue = .restoreIncomplete }
            }
        }
    }

    private func refreshDisplayAvailability() {
        let activeIDs = displayChanges.activeDisplayIDs()
        isBuiltInDisplayActive = brightness.builtInDisplayID().map { activeIDs.contains($0) } ?? false
    }

    // MARK: - Shared

    private func startColorDimmingChecks() {
        colorDimmingTask?.cancel()
        colorDimmingTask = Task { [weak self, colorDimmingCheckInterval] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: colorDimmingCheckInterval)
                } catch {
                    return
                }
                self?.reapplyColorDimming()
            }
        }
    }

    private func becomeActive(_ mode: StandbyMode) {
        self.mode = mode
        state = .active
        isExitShortcutEnabled = exitShortcut.start { [weak self] in
            self?.exitFromShortcut()
        }
    }

    private func exitFromShortcut() {
        guard state == .active else { return }
        shortcutExitTask = Task { [weak self] in
            await self?.exit()
        }
    }

    /// Restores `snapshot`, releases the awake hold and leaves standby. Anything that could not be
    /// restored stays in the store: for a display that is off, until it turns on; otherwise for
    /// `recoverIfNeeded()` on the next launch.
    private func finishRestoring(_ snapshot: StandbySnapshot?, suppressRestoreIssue: Bool = false) async {
        colorDimmingTask?.cancel()
        colorDimmingTask = nil
        displayChangeBurstTask?.cancel()
        displayChangeBurstTask = nil
        let hadColorDimming = !colorDimmedDisplayIDs.isEmpty
        for displayID in colorDimmedDisplayIDs {
            gamma.restore(displayID)
        }
        colorDimmedDisplayIDs = []
        let remaining = await restore(snapshot)
        if hadColorDimming {
            // Lid changes during standby make MonitorControl adopt the dimmed colors as its full brightness.
            gamma.announceColorsRestored()
        }
        power.releaseAwake()
        activeSnapshot = nil
        mode = nil
        state = .inactive
        if let remaining {
            snapshotStore.save(remaining)
            if !suppressRestoreIssue && hasFailures(remaining) {
                presentedIssue = .restoreIncomplete
            }
        } else {
            snapshotStore.clear()
            if presentedIssue == .restoreIncomplete { presentedIssue = nil }
        }
        if retryAfterExit {
            retryAfterExit = false
            scheduleWakeRestoreRetries()
        }
        if remaining == nil || !suppressRestoreIssue { onDidExit?() }
    }

    /// Displays come back first so windows return before brightness changes. Settings of displays that
    /// are off are left for later. Returns what is still not restored, or nil when everything is back.
    private func restore(_ snapshot: StandbySnapshot?) async -> StandbySnapshot? {
        guard var remaining = snapshot else { return nil }
        if !remaining.disabledDisplayIDs.isEmpty {
            let stillDisabled = await externalDisplays.enableDisplays(
                remaining.disabledDisplayIDs, matching: remaining.disabledDisplayIdentities
            )
            remaining.disabledDisplayIDs = stillDisabled
            remaining.disabledDisplayIdentities.removeAll { !stillDisabled.contains($0.displayID) }
        }
        let activeIDs = displayChanges.activeDisplayIDs()
        var stillDimmed: [StandbySnapshot.ExternalDisplayState] = []
        for external in remaining.dimmedExternalDisplays {
            let isRestored = activeIDs.contains(external.displayID)
                ? await externalBrightness.setBrightness(external.brightness, of: external.displayID)
                : false
            if !isRestored {
                stillDimmed.append(external)
            }
        }
        remaining.dimmedExternalDisplays = stillDimmed
        if let builtIn = remaining.builtInDisplay, activeIDs.contains(builtIn.displayID) {
            let isBrightnessRestored = brightness.setBrightness(builtIn.brightness, of: builtIn.displayID)
            let isAutoBrightnessRestored = builtIn.isAutoBrightnessEnabled != true
                || brightness.setAutoBrightnessEnabled(true, of: builtIn.displayID)
            if isBrightnessRestored && isAutoBrightnessRestored {
                remaining.builtInDisplay = nil
            }
        }
        return remaining.isEmpty ? nil : remaining
    }

    /// True when something could not be restored although its display is on.
    private func hasFailures(_ snapshot: StandbySnapshot) -> Bool {
        let activeIDs = displayChanges.activeDisplayIDs()
        return !snapshot.disabledDisplayIDs.isEmpty
            || snapshot.builtInDisplay.map { activeIDs.contains($0.displayID) } == true
            || snapshot.dimmedExternalDisplays.contains { activeIDs.contains($0.displayID) }
    }

    /// The settings that wait for a display that is off; nil when there are none.
    private func pendingPart(of snapshot: StandbySnapshot) -> StandbySnapshot? {
        let activeIDs = displayChanges.activeDisplayIDs()
        let pending = StandbySnapshot(
            builtInDisplay: snapshot.builtInDisplay.flatMap { activeIDs.contains($0.displayID) ? nil : $0 },
            disabledDisplayIDs: [],
            dimmedExternalDisplays: snapshot.dimmedExternalDisplays.filter { !activeIDs.contains($0.displayID) }
        )
        return pending.isEmpty ? nil : pending
    }
}
