import Foundation

nonisolated enum StandbyIssue: Equatable, Sendable {
    case nothingToReduce
    case brightnessUnchanged
    case externalDisplaysStillOn
    case screensDidNotSleep
    case restoreIncomplete

    var title: String {
        switch self {
        case .nothingToReduce: "无法开始暗屏值守"
        case .brightnessUnchanged: "内建屏幕亮度没有调低"
        case .externalDisplaysStillOn: "有外接显示器没有断开"
        case .screensDidNotSleep: "无法熄灭屏幕"
        case .restoreIncomplete: "显示设置没有完全恢复"
        }
    }

    var message: String {
        switch self {
        case .nothingToReduce:
            "没能调低内建屏幕亮度，也没能断开外接显示器。合盖使用时没有内建屏幕，暗屏值守不可用。"
        case .brightnessUnchanged:
            "外接显示器已断开，内建屏幕保持原来的亮度。可以按键盘上的亮度键手动调暗。"
        case .externalDisplaysStillOn:
            "内建屏幕已调到最暗。请手动关闭仍亮着的外接显示器。"
        case .screensDidNotSleep:
            "系统没有响应熄屏请求，值守没有开始。"
        case .restoreIncomplete:
            "请在系统设置的「显示器」中调回亮度和自动调节亮度。外接显示器没有亮起时，拔插一次连接线。"
        }
    }
}
