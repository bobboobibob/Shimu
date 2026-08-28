nonisolated enum DesktopSceneStatus: Equatable, Sendable {
    case applied(name: String)
    case appliedMetadataSaveFailed(name: String)
    case failedAndRestored
    case failedAndRollbackIncomplete

    var message: String {
        switch self {
        case .applied(let name):
            "已应用“\(name)”"
        case .appliedMetadataSaveFailed(let name):
            "已应用“\(name)”，但最近使用时间未保存。"
        case .failedAndRestored:
            "组合应用失败，已恢复原来的桌面状态。"
        case .failedAndRollbackIncomplete:
            "组合应用失败，而且部分桌面状态未能恢复。请检查当前壁纸和外观。"
        }
    }
}

