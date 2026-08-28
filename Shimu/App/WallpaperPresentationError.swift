import Foundation

enum WallpaperPresentationError: Equatable, Identifiable {
    case fileAccessDenied
    case fileSelectionFailed
    case noScreens
    case snapshotFailed
    case applyFailed
    case rollbackPartiallyFailed

    var id: String {
        switch self {
        case .fileAccessDenied: "file-access-denied"
        case .fileSelectionFailed: "file-selection-failed"
        case .noScreens: "no-screens"
        case .snapshotFailed: "snapshot-failed"
        case .applyFailed: "apply-failed"
        case .rollbackPartiallyFailed: "rollback-partially-failed"
        }
    }

    var title: String {
        switch self {
        case .rollbackPartiallyFailed:
            "壁纸未完全恢复"
        default:
            "无法应用壁纸"
        }
    }

    var message: String {
        switch self {
        case .fileAccessDenied:
            "时幕无法读取所选图片。请重新选择该图片并再次尝试。"
        case .fileSelectionFailed:
            "系统文件选择器没有返回可用图片。请重新选择。"
        case .noScreens:
            "当前没有可用显示器。连接显示器后再试。"
        case .snapshotFailed:
            "时幕无法读取当前壁纸，因此没有执行任何更改。"
        case .applyFailed:
            "新壁纸未能应用，已经恢复此前成功更改的显示器。"
        case .rollbackPartiallyFailed:
            "应用新壁纸失败，而且部分显示器未能恢复。请在系统设置中检查当前壁纸。"
        }
    }

    init?(result: DesktopWallpaperApplyResult) {
        switch result {
        case .success:
            return nil
        case .noScreens:
            self = .noScreens
        case .snapshotFailed:
            self = .snapshotFailed
        case .applyFailed:
            self = .applyFailed
        case .rollbackPartiallyFailed:
            self = .rollbackPartiallyFailed
        }
    }
}
