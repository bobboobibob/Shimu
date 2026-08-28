import Foundation

nonisolated struct DesktopSceneDraft: Equatable, Identifiable, Sendable {
    let id: UUID
    let originalScene: DesktopScene?
    let wallpaperURL: URL?
    let wallpaperDisplayName: String
    var name: String
    var appearance: SystemAppearanceMode
    let createdAt: Date

    var normalizedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValid: Bool {
        (1...40).contains(normalizedName.count)
    }

    static func create(
        from item: WallpaperItem,
        appearance: SystemAppearanceMode,
        now: Date
    ) -> DesktopSceneDraft {
        DesktopSceneDraft(
            id: UUID(),
            originalScene: nil,
            wallpaperURL: item.url,
            wallpaperDisplayName: item.displayName,
            name: item.url.deletingPathExtension().lastPathComponent,
            appearance: appearance,
            createdAt: now
        )
    }

    static func edit(_ scene: DesktopScene) -> DesktopSceneDraft {
        DesktopSceneDraft(
            id: scene.id,
            originalScene: scene,
            wallpaperURL: nil,
            wallpaperDisplayName: scene.wallpaperDisplayName,
            name: scene.name,
            appearance: scene.appearance,
            createdAt: scene.createdAt
        )
    }
}

#if DEBUG
extension DesktopSceneDraft {
    static func fixture(name: String = "工作") -> DesktopSceneDraft {
        DesktopSceneDraft(
            id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
            originalScene: nil,
            wallpaperURL: URL(fileURLWithPath: "/tmp/scene.jpg"),
            wallpaperDisplayName: "scene.jpg",
            name: name,
            appearance: .light,
            createdAt: Date(timeIntervalSinceReferenceDate: 10)
        )
    }
}
#endif

