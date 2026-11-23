import Foundation

@MainActor
final class LiveSystemPowerController: SystemPowerControlling {
    private static let reason = "时幕值守模式：保持 Mac 运行，供 AI 继续工作"

    private var activity: (any NSObjectProtocol)?

    func holdAwake() {
        releaseAwake()
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.idleSystemSleepDisabled, .idleDisplaySleepDisabled],
            reason: Self.reason
        )
    }

    func releaseAwake() {
        guard let activity else { return }
        ProcessInfo.processInfo.endActivity(activity)
        self.activity = nil
    }
}
