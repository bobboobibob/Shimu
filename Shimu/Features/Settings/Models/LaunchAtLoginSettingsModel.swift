import Observation

@Observable
final class LaunchAtLoginSettingsModel {
    private(set) var status: LaunchAtLoginStatus
    private(set) var presentedError: LaunchAtLoginSettingsError?

    var isRequestedEnabled: Bool {
        status == .enabled || status == .requiresApproval
    }

    var isEffectivelyEnabled: Bool {
        status == .enabled
    }

    var requiresApproval: Bool {
        status == .requiresApproval
    }

    var isUnavailable: Bool {
        status == .unavailable
    }

    var isPresentingError: Bool {
        get { presentedError != nil }
        set {
            if !newValue {
                presentedError = nil
            }
        }
    }

    @ObservationIgnored private let service: any LaunchAtLoginServicing

    init(service: any LaunchAtLoginServicing) {
        self.service = service
        status = service.status
    }

    static func live() -> LaunchAtLoginSettingsModel {
        LaunchAtLoginSettingsModel(service: SystemLaunchAtLoginService())
    }

    func refresh() {
        status = service.status
    }

    func setRequestedEnabled(_ isEnabled: Bool) {
        presentedError = nil
        refresh()
        guard isEnabled != isRequestedEnabled else {
            return
        }

        defer { refresh() }
        do {
            if isEnabled {
                try service.enable()
            } else {
                try service.disable()
            }
        } catch {
            presentedError = isEnabled ? .enableFailed : .disableFailed
        }
    }

    func openSystemLoginItemsSettings() {
        service.openSystemSettings()
    }

    func dismissError() {
        presentedError = nil
    }
}
