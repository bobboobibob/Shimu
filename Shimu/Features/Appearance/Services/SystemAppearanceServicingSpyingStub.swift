#if DEBUG
@MainActor
final class SystemAppearanceServicingSpyingStub: SystemAppearanceServicing {
    var currentModeToReturn: SystemAppearanceMode = .light
    var currentModeErrorToThrow: SystemAppearanceError?
    var setModeErrorToThrow: SystemAppearanceError?
    var setModeErrorsByCallIndex: [Int: SystemAppearanceError] = [:]
    private(set) var currentModeCallCount = 0
    private(set) var setModeCalls: [SystemAppearanceMode] = []

    func currentMode() throws -> SystemAppearanceMode {
        currentModeCallCount += 1
        if let currentModeErrorToThrow {
            throw currentModeErrorToThrow
        }
        return currentModeToReturn
    }

    func setMode(_ mode: SystemAppearanceMode) throws {
        let callIndex = setModeCalls.count
        setModeCalls.append(mode)
        if let error = setModeErrorsByCallIndex[callIndex] {
            throw error
        }
        if let setModeErrorToThrow {
            throw setModeErrorToThrow
        }
    }
}
#endif
