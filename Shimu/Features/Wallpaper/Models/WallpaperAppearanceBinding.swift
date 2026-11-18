nonisolated struct WallpaperAppearanceBinding: Equatable, Sendable {
    var lightFileName: String?
    var darkFileName: String?

    static let empty = WallpaperAppearanceBinding()

    func fileName(for mode: SystemAppearanceMode) -> String? {
        switch mode {
        case .light: lightFileName
        case .dark: darkFileName
        }
    }

    mutating func setFileName(_ fileName: String?, for mode: SystemAppearanceMode) {
        switch mode {
        case .light: lightFileName = fileName
        case .dark: darkFileName = fileName
        }
    }

    var isEmpty: Bool { lightFileName == nil && darkFileName == nil }

    func modes(boundTo fileName: String) -> Set<SystemAppearanceMode> {
        Set(SystemAppearanceMode.allCases.filter { self.fileName(for: $0) == fileName })
    }
}

#if DEBUG
extension WallpaperAppearanceBinding {
    static func fixture(lightFileName: String? = nil, darkFileName: String? = nil) -> Self {
        Self(lightFileName: lightFileName, darkFileName: darkFileName)
    }
}
#endif
