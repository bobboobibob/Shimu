@testable import Shimu

final class LaunchAtLoginServicingSpyingStub: LaunchAtLoginServicing {
    var statusToReturn: LaunchAtLoginStatus = .disabled
    var statusAfterEnabling: LaunchAtLoginStatus?
    var statusAfterDisabling: LaunchAtLoginStatus?
    var enableErrorToThrow: (any Error)?
    var disableErrorToThrow: (any Error)?
    private(set) var enableCallCount = 0
    private(set) var disableCallCount = 0
    private(set) var openSystemSettingsCallCount = 0

    var status: LaunchAtLoginStatus {
        statusToReturn
    }

    func enable() throws {
        enableCallCount += 1
        if let enableErrorToThrow {
            throw enableErrorToThrow
        }
        if let statusAfterEnabling {
            statusToReturn = statusAfterEnabling
        }
    }

    func disable() throws {
        disableCallCount += 1
        if let disableErrorToThrow {
            throw disableErrorToThrow
        }
        if let statusAfterDisabling {
            statusToReturn = statusAfterDisabling
        }
    }

    func openSystemSettings() {
        openSystemSettingsCallCount += 1
    }
}
