nonisolated enum DesktopSceneStoreError: Error, Equatable, Sendable {
    case decodingFailed
    case unsupportedSchema
    case writeFailed

    var message: String {
        switch self {
        case .decodingFailed:
            "组合数据无法读取，原文件已保留。"
        case .unsupportedSchema:
            "组合数据来自不受支持的版本，原文件已保留。"
        case .writeFailed:
            "组合未能保存，请稍后重试。"
        }
    }
}

