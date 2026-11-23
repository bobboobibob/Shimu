import Foundation

/// How Shimu keeps the Mac working for AI agents while using less power.
nonisolated enum StandbyMode: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Every display sleeps and the system stays awake. The screen locks, so only terminal work continues.
    case screensOff
    /// The built-in display stays on and unlocked at minimum brightness and external displays are
    /// disabled, so agents that take screenshots and click keep working.
    case dimmed

    var id: Self { self }

    var title: String {
        switch self {
        case .screensOff: "熄屏值守"
        case .dimmed: "暗屏值守"
        }
    }

    var activeTitle: String {
        switch self {
        case .screensOff: "熄屏值守中"
        case .dimmed: "暗屏值守中"
        }
    }

    /// Who the mode is for; shown as the menu section header.
    var audience: String {
        switch self {
        case .screensOff: "AI 只在终端里工作"
        case .dimmed: "AI 需要截屏和点按"
        }
    }

    var explanation: String {
        switch self {
        case .screensOff:
            "所有屏幕会在 1 秒后熄灭，Mac 保持运行，终端里的 AI 任务不受影响。熄屏后 Mac 会锁屏，AI 无法再截屏和点按。解锁后自动结束值守。"
        case .dimmed:
            "内建屏幕调到最暗并保持解锁，外接显示器会断开，窗口会移到内建屏幕，AI 可以继续截屏和点按。这期间任何人都能使用这台 Mac。点菜单栏里的「结束值守」恢复原来的亮度和显示器。"
        }
    }

    var systemImage: String {
        switch self {
        case .screensOff: "moon.zzz"
        case .dimmed: "sun.min"
        }
    }
}
