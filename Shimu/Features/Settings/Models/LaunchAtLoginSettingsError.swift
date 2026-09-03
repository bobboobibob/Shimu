enum LaunchAtLoginSettingsError: Equatable {
    case enableFailed
    case disableFailed

    var title: String {
        switch self {
        case .enableFailed:
            "无法开启登录启动"
        case .disableFailed:
            "无法关闭登录启动"
        }
    }

    var message: String {
        switch self {
        case .enableFailed:
            "时幕没能添加到登录项。请稍后重试，或前往系统设置检查登录项。"
        case .disableFailed:
            "时幕没能从登录项中移除。请稍后重试，或前往系统设置检查登录项。"
        }
    }
}
