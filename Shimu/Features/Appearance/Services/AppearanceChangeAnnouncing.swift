@MainActor
protocol AppearanceChangeAnnouncing: AnyObject {
    func announce(_ mode: SystemAppearanceMode)
}
