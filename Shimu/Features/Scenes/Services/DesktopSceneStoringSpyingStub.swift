#if DEBUG
actor DesktopSceneStoringSpyingStub: DesktopSceneStoring {
    private var scenesToLoad: [DesktopScene] = []
    private var loadError: DesktopSceneStoreError?
    private var saveError: DesktopSceneStoreError?
    private(set) var savedBatches: [[DesktopScene]] = []

    init(scenes: [DesktopScene] = []) {
        scenesToLoad = scenes
    }

    func configureLoad(scenes: [DesktopScene], error: DesktopSceneStoreError? = nil) {
        scenesToLoad = scenes
        loadError = error
    }

    func configureSave(error: DesktopSceneStoreError?) {
        saveError = error
    }

    func load() async throws -> [DesktopScene] {
        if let loadError { throw loadError }
        return scenesToLoad
    }

    func save(_ scenes: [DesktopScene]) async throws {
        if let saveError { throw saveError }
        savedBatches.append(scenes)
        scenesToLoad = scenes
    }
}
#endif
