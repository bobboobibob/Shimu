import Darwin
import Foundation

/// Restarts `com.apple.wallpaper.agent`.
///
/// WallpaperAgent keeps the store in memory and writes it back whenever its state changes, so a store edit
/// only takes effect after a restart. SIGKILL is used on purpose: a graceful quit may flush the old state
/// over the edited file. launchd relaunches the agent (`KeepAlive.AfterInitialDemand`, `ThrottleInterval` 1s).
actor LiveWallpaperAgentRestarter: WallpaperAgentRestarting {
    private let processName = "WallpaperAgent"
    private let minimumSpacing: Duration
    private let relaunchTimeout: Duration
    private let settleDelay: Duration
    private var lastRestart: ContinuousClock.Instant?

    init(
        minimumSpacing: Duration = .seconds(2),
        relaunchTimeout: Duration = .seconds(5),
        settleDelay: Duration = .milliseconds(500)
    ) {
        self.minimumSpacing = minimumSpacing
        self.relaunchTimeout = relaunchTimeout
        self.settleDelay = settleDelay
    }

    func waitUntilRestartAllowed() async {
        guard let lastRestart else { return }
        let remaining = minimumSpacing - (ContinuousClock.now - lastRestart)
        guard remaining > .zero else { return }
        try? await Task.sleep(for: remaining)
    }

    func restart() async throws {
        let previousIDs = RunningProcessLookup.processIDs(named: processName)
        lastRestart = .now
        // Not running: launchd starts it on demand and it reads the edited store then.
        guard !previousIDs.isEmpty else { return }

        for processID in previousIDs where kill(processID, SIGKILL) != 0 && errno != ESRCH {
            throw WallpaperAgentRestartError.signalFailed(errno: errno)
        }

        let deadline = ContinuousClock.now + relaunchTimeout
        while ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(100))
            let currentIDs = RunningProcessLookup.processIDs(named: processName)
            if !currentIDs.isEmpty, currentIDs.isDisjoint(with: previousIDs) {
                try await Task.sleep(for: settleDelay)
                return
            }
        }
        throw WallpaperAgentRestartError.relaunchTimedOut
    }
}

nonisolated enum RunningProcessLookup {
    /// Process IDs owned by the current user whose executable name matches `name`.
    static func processIDs(named name: String) -> Set<pid_t> {
        let estimatedCount = proc_listallpids(nil, 0)
        guard estimatedCount > 0 else { return [] }

        var processIDs = [pid_t](repeating: 0, count: Int(estimatedCount) * 2)
        let filledCount = proc_listallpids(
            &processIDs,
            Int32(processIDs.count * MemoryLayout<pid_t>.size)
        )
        guard filledCount > 0 else { return [] }

        let userID = getuid()
        var nameBuffer = [CChar](repeating: 0, count: 256)
        var matches: Set<pid_t> = []
        for processID in processIDs.prefix(Int(filledCount)) where processID > 0 {
            let nameLength = proc_name(processID, &nameBuffer, UInt32(nameBuffer.count))
            guard nameLength > 0,
                  String(
                      decoding: nameBuffer.prefix(Int(nameLength)).map { UInt8(bitPattern: $0) },
                      as: UTF8.self
                  ) == name else { continue }

            var info = proc_bsdshortinfo()
            let infoSize = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            guard proc_pidinfo(processID, PROC_PIDT_SHORTBSDINFO, 0, &info, infoSize) == infoSize,
                  info.pbsi_uid == userID else { continue }
            matches.insert(processID)
        }
        return matches
    }
}
