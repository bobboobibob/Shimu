import Foundation

nonisolated struct DesktopScene: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let wallpaperBookmark: Data
    let wallpaperDisplayName: String
    let appearance: SystemAppearanceMode
    let createdAt: Date
    let updatedAt: Date
    let lastUsedAt: Date?

    static func sortedForDisplay(_ scenes: [DesktopScene]) -> [DesktopScene] {
        scenes.sorted { lhs, rhs in
            switch (lhs.lastUsedAt, rhs.lastUsedAt) {
            case let (lhsDate?, rhsDate?) where lhsDate != rhsDate:
                return lhsDate > rhsDate
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt > rhs.createdAt
                }
                return lhs.id.uuidString < rhs.id.uuidString
            }
        }
    }
}

#if DEBUG
extension DesktopScene {
    static func fixture(
        id: UUID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
        name: String = "工作",
        wallpaperBookmark: Data = Data([1, 2, 3]),
        wallpaperDisplayName: String = "scene.jpg",
        appearance: SystemAppearanceMode = .light,
        createdAt: Date = Date(timeIntervalSinceReferenceDate: 10),
        updatedAt: Date = Date(timeIntervalSinceReferenceDate: 10),
        lastUsedAt: Date? = nil
    ) -> DesktopScene {
        DesktopScene(
            id: id,
            name: name,
            wallpaperBookmark: wallpaperBookmark,
            wallpaperDisplayName: wallpaperDisplayName,
            appearance: appearance,
            createdAt: createdAt,
            updatedAt: updatedAt,
            lastUsedAt: lastUsedAt
        )
    }
}
#endif

