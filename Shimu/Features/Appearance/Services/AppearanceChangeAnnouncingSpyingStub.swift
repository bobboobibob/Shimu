#if DEBUG
@MainActor
final class AppearanceChangeAnnouncingSpyingStub: AppearanceChangeAnnouncing {
    private(set) var announcedModes: [SystemAppearanceMode] = []

    func announce(_ mode: SystemAppearanceMode) {
        announcedModes.append(mode)
    }
}
#endif
