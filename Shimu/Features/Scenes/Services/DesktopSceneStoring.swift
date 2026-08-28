nonisolated protocol DesktopSceneStoring: Sendable {
    func load() async throws -> [DesktopScene]
    func save(_ scenes: [DesktopScene]) async throws
}

