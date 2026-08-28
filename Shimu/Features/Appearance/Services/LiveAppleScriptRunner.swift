import Carbon
import Foundation

@MainActor
final class LiveAppleScriptRunner: AppleScriptRunning {
    func booleanResult(for source: String) throws -> Bool {
        let descriptor = try execute(source)
        guard descriptor.descriptorType == typeBoolean else {
            throw AppleScriptRunnerError.malformedResult
        }
        return descriptor.booleanValue
    }

    func executeCommand(_ source: String) throws {
        _ = try execute(source)
    }

    private func execute(_ source: String) throws -> NSAppleEventDescriptor {
        guard let script = NSAppleScript(source: source) else {
            throw AppleScriptRunnerError.compilationFailed
        }

        var errorInfo: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            throw AppleScriptRunnerError.executionFailed(
                number: errorInfo[NSAppleScript.errorNumber] as? Int
            )
        }
        return descriptor
    }
}
