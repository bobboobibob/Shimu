import Foundation

@MainActor
final class LiveSystemPowerController: SystemPowerControlling {
    private static let reason = "时幕值守模式：保持 Mac 运行，供 AI 继续工作"

    private var activity: (any NSObjectProtocol)?

    func holdAwake(keepingDisplaysOn: Bool) {
        releaseAwake()
        var options: ProcessInfo.ActivityOptions = [.idleSystemSleepDisabled]
        if keepingDisplaysOn {
            options.insert(.idleDisplaySleepDisabled)
        }
        activity = ProcessInfo.processInfo.beginActivity(options: options, reason: Self.reason)
    }

    func releaseAwake() {
        guard let activity else { return }
        ProcessInfo.processInfo.endActivity(activity)
        self.activity = nil
    }

    func sleepDisplaysNow() async -> Bool {
        // Apple silicon has no IODisplayWrangler; pmset is the supported way to sleep displays on demand.
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["displaysleepnow"]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { finishedProcess in
                continuation.resume(returning: finishedProcess.terminationStatus == 0)
            }
            do {
                try process.run()
            } catch {
                continuation.resume(returning: false)
            }
        }
    }
}
