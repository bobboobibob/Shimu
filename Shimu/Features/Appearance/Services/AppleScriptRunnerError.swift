enum AppleScriptRunnerError: Error, Equatable {
    case compilationFailed
    case executionFailed(number: Int?)
    case malformedResult
}
