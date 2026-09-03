protocol LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus { get }

    func enable() throws
    func disable() throws
    func openSystemSettings()
}
