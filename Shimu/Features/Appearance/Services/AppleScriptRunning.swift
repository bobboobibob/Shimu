@MainActor
protocol AppleScriptRunning: AnyObject {
    func booleanResult(for source: String) throws -> Bool
    func executeCommand(_ source: String) throws
}
