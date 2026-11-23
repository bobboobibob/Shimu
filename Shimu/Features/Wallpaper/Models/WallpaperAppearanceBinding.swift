nonisolated struct WallpaperAppearanceBinding: Equatable, Sendable {
    private(set) var lightFileNames: Set<String>
    private(set) var darkFileNames: Set<String>
    private(set) var lastUsedLightFileName: String?
    private(set) var lastUsedDarkFileName: String?

    static let empty = WallpaperAppearanceBinding()

    /// 丢弃空文件名；"上次使用"必须属于对应集合，否则丢弃。
    init(
        lightFileNames: Set<String> = [],
        darkFileNames: Set<String> = [],
        lastUsedLightFileName: String? = nil,
        lastUsedDarkFileName: String? = nil
    ) {
        let light = lightFileNames.filter { !$0.isEmpty }
        let dark = darkFileNames.filter { !$0.isEmpty }
        self.lightFileNames = light
        self.darkFileNames = dark
        self.lastUsedLightFileName = lastUsedLightFileName.flatMap { light.contains($0) ? $0 : nil }
        self.lastUsedDarkFileName = lastUsedDarkFileName.flatMap { dark.contains($0) ? $0 : nil }
    }

    var isEmpty: Bool { lightFileNames.isEmpty && darkFileNames.isEmpty }

    func fileNames(for mode: SystemAppearanceMode) -> Set<String> {
        switch mode {
        case .light: lightFileNames
        case .dark: darkFileNames
        }
    }

    func lastUsedFileName(for mode: SystemAppearanceMode) -> String? {
        switch mode {
        case .light: lastUsedLightFileName
        case .dark: lastUsedDarkFileName
        }
    }

    func modes(boundTo fileName: String) -> Set<SystemAppearanceMode> {
        Set(SystemAppearanceMode.allCases.filter { fileNames(for: $0).contains(fileName) })
    }

    /// 用户点选这张壁纸后，系统应切换到的外观。
    /// 只归属一种外观且与当前外观不同才返回；两种都归属、都未归属或已是该外观时返回 nil。
    func targetAppearance(
        for fileName: String,
        currentMode: SystemAppearanceMode?
    ) -> SystemAppearanceMode? {
        let assignedModes = modes(boundTo: fileName)
        guard assignedModes.count == 1,
              let mode = assignedModes.first,
              mode != currentMode else { return nil }
        return mode
    }

    mutating func setFileName(_ fileName: String, isAssigned: Bool, for mode: SystemAppearanceMode) {
        guard !fileName.isEmpty else { return }
        var names = fileNames(for: mode)
        var lastUsed = lastUsedFileName(for: mode)
        if isAssigned {
            names.insert(fileName)
        } else {
            names.remove(fileName)
            if lastUsed == fileName { lastUsed = nil }
        }
        replace(names, lastUsed: lastUsed, for: mode)
    }

    /// 把文件记为它所归属的每种外观的"上次使用"；不归属任何外观时不变。
    mutating func recordUsage(of fileName: String) {
        for mode in SystemAppearanceMode.allCases where fileNames(for: mode).contains(fileName) {
            replace(fileNames(for: mode), lastUsed: fileName, for: mode)
        }
    }

    /// 外观切换时的选择规则：
    /// 1. 当前壁纸已归属该外观 → 保持；
    /// 2. 否则该外观上次使用的那张；
    /// 3. 否则图库顺序中第一张归属该外观的图；
    /// 4. 没有可用候选 → nil。
    /// `orderedFileNames` 是当前图库按显示顺序排列的文件名，不在其中的归属会被忽略。
    func preferredFileName(
        for mode: SystemAppearanceMode,
        currentFileName: String?,
        orderedFileNames: [String]
    ) -> String? {
        let assigned = fileNames(for: mode)
        let available = orderedFileNames.filter { assigned.contains($0) }
        guard let firstAvailable = available.first else { return nil }
        if let currentFileName, available.contains(currentFileName) {
            return currentFileName
        }
        if let lastUsed = lastUsedFileName(for: mode), available.contains(lastUsed) {
            return lastUsed
        }
        return firstAvailable
    }

    private mutating func replace(_ names: Set<String>, lastUsed: String?, for mode: SystemAppearanceMode) {
        switch mode {
        case .light:
            lightFileNames = names
            lastUsedLightFileName = lastUsed
        case .dark:
            darkFileNames = names
            lastUsedDarkFileName = lastUsed
        }
    }
}

#if DEBUG
extension WallpaperAppearanceBinding {
    static func fixture(
        lightFileNames: Set<String> = [],
        darkFileNames: Set<String> = [],
        lastUsedLightFileName: String? = nil,
        lastUsedDarkFileName: String? = nil
    ) -> Self {
        Self(
            lightFileNames: lightFileNames,
            darkFileNames: darkFileNames,
            lastUsedLightFileName: lastUsedLightFileName,
            lastUsedDarkFileName: lastUsedDarkFileName
        )
    }
}
#endif
