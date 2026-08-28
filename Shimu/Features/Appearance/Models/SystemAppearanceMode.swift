nonisolated enum SystemAppearanceMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case light
    case dark

    var id: Self { self }

    var title: String {
        switch self {
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var systemImage: String {
        switch self {
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}
