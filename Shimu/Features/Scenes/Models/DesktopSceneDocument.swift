nonisolated struct DesktopSceneDocument: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let scenes: [DesktopScene]

    init(schemaVersion: Int = 1, scenes: [DesktopScene]) {
        self.schemaVersion = schemaVersion
        self.scenes = scenes
    }
}

