@MainActor
protocol SystemAppearanceServicing: AnyObject {
    func currentMode() throws -> SystemAppearanceMode
    func setMode(_ mode: SystemAppearanceMode) throws
}
