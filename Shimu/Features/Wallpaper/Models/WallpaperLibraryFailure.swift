enum WallpaperLibraryFailure: Equatable {
    case bookmarkCreationFailed
    case enumerationFailed
    case serviceUnavailable

    var message: String {
        switch self {
        case .bookmarkCreationFailed:
            "无法保存该文件夹的访问权限。请重新选择。"
        case .enumerationFailed:
            "无法读取该文件夹中的壁纸。请检查文件夹后重试。"
        case .serviceUnavailable:
            "壁纸图库暂时不可用。请重新打开时幕。"
        }
    }
}

