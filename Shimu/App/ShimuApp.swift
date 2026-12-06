import SwiftUI

@main
struct ShimuApp: App {
    @State private var appModel: ShimuAppModel
    @State private var standby: StandbyController

    init() {
        if Self.isRealUserSession {
            SandboxPreferencesMigration.migrateIfNeeded()
        }
        let standby = StandbyController.live()
        _standby = State(initialValue: standby)
        // Restarting WallpaperAgent while displays are being disabled or restored is an untested
        // combination, so the all-Spaces fan-out waits until standby is fully over.
        let model = ShimuAppModel.live(
            isAllSpacesSuspended: { standby.state != .inactive },
            isScheduleSuspended: { standby.state != .inactive }
        )
        if Self.isRealUserSession {
            standby.onDidExit = { [weak model] in model?.checkWallpaperScheduleIfNeeded() }
        }
        _appModel = State(initialValue: model)
        Task { @MainActor in
            if Self.isRealUserSession {
                standby.startMonitoringDisplays()
                await standby.recoverIfNeeded()
            }
            guard !ShimuRuntimeEnvironment.isHostingUnitTests else { return }
            model.startAppearanceFollowing()
            await model.restoreWallpaperLibraryIfNeeded()
            if Self.isRealUserSession { model.syncWallpaperSchedule() }
        }

        #if DEBUG
        if ShimuUITestConfiguration.isEnabled {
            Task { @MainActor in
                await Task.yield()
                ShimuUITestWindowController.shared.show(appModel: model, standby: standby)
            }
        }
        #endif
    }

    /// Unit-test hosts and UI-test scenarios must not touch the user's real preferences or displays.
    private static var isRealUserSession: Bool {
        if ShimuRuntimeEnvironment.isHostingUnitTests {
            return false
        }
        #if DEBUG
        if ShimuUITestConfiguration.isEnabled {
            return false
        }
        #endif
        return true
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarRootView()
                .environment(appModel)
                .environment(standby)
        } label: {
            Image(systemName: standby.state == .active ? "sun.min" : "photo.on.rectangle")
                .accessibilityLabel("时幕")
        }
        .menuBarExtraStyle(.window)

        settingsScene
    }

    private var settingsScene: some Scene {
        if #available(macOS 15, *) {
            return Settings {
                AppSettingsView()
                    .environment(appModel)
                    .windowMinimizeBehavior(.disabled)
            }
            .windowResizability(.contentSize)
            .restorationBehavior(.disabled)
        }
        return Settings {
            AppSettingsView()
                .environment(appModel)
        }
        .windowResizability(.contentSize)
    }
}
