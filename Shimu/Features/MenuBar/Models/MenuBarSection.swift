nonisolated enum MenuBarSection: String, CaseIterable, Hashable, Identifiable {
    case wallpapers
    case scenes

    var id: Self { self }

    var title: String {
        switch self {
        case .wallpapers: "壁纸库"
        case .scenes: "我的组合"
        }
    }

    var systemImage: String {
        switch self {
        case .wallpapers: "photo.on.rectangle.angled"
        case .scenes: "rectangle.3.group"
        }
    }
}
