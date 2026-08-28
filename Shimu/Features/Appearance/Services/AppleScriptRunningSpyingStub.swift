#if DEBUG
@MainActor
final class AppleScriptRunningSpyingStub: AppleScriptRunning {
    var booleanResultToReturn = false
    var booleanErrorToThrow: (any Error)?
    var commandErrorToThrow: (any Error)?
    private(set) var booleanScripts: [String] = []
    private(set) var commandScripts: [String] = []

    func booleanResult(for source: String) throws -> Bool {
        booleanScripts.append(source)
        if let booleanErrorToThrow {
            throw booleanErrorToThrow
        }
        return booleanResultToReturn
    }

    func executeCommand(_ source: String) throws {
        commandScripts.append(source)
        if let commandErrorToThrow {
            throw commandErrorToThrow
        }
    }
}
#endif
