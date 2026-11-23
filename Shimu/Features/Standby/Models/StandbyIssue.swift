import Foundation

nonisolated enum StandbyIssue: Equatable, Sendable {
    case nothingToReduce
    case brightnessUnchanged
    case externalDisplaysStillOn
    case exitShortcutUnavailable
    case restoreIncomplete

    var title: String {
        switch self {
        case .nothingToReduce: "无法开始值守"
        case .brightnessUnchanged: "内建屏幕亮度没有调低"
        case .externalDisplaysStillOn: "有外接显示器没有断开"
        case .exitShortcutUnavailable: "连按三下 Esc 暂时不能退出"
        case .restoreIncomplete: "显示设置没有完全恢复"
        }
    }

    var message: String {
        switch self {
        case .nothingToReduce:
            "没能调低内建屏幕亮度，也没能断开外接显示器。合盖使用时没有内建屏幕，值守模式不可用。"
        case .brightnessUnchanged:
            "外接显示器已断开，内建屏幕保持原来的亮度。可以按键盘上的亮度键手动调暗。"
        case .externalDisplaysStillOn:
            "内建屏幕已调到最暗。请手动关闭仍亮着的外接显示器。"
        case .exitShortcutUnavailable:
            "时幕还没有「输入监控」权限。请在「系统设置 → 隐私与安全性 → 输入监控」中允许时幕。现在可以先按键盘上的亮度键调亮屏幕，再点「结束值守」。"
        case .restoreIncomplete:
            "请在系统设置的「显示器」中调回亮度和自动调节亮度。外接显示器没有亮起时，拔插一次连接线。"
        }
    }
}
