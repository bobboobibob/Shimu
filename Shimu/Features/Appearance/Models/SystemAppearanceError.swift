enum SystemAppearanceError: Error, Equatable {
    case permissionDenied
    case systemEventsUnavailable
    case malformedResult
    case executionFailed

    var message: String {
        switch self {
        case .permissionDenied:
            "没有自动化权限。请前往“系统设置 → 隐私与安全性 → 自动化”，允许时幕控制 System Events。"
        case .systemEventsUnavailable:
            "System Events 当前不可用，请稍后重试。"
        case .malformedResult:
            "系统返回了无法识别的外观状态，请稍后重试。"
        case .executionFailed:
            "系统外观切换失败，请稍后重试。"
        }
    }
}
