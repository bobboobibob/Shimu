import SwiftUI

@main
struct ShimuApp: App {
    @State private var appModel: ShimuAppModel

    init() {
        if Self.shouldMigrateSandboxPreferences {
            SandboxPreferencesMigration.migrateIfNeeded()
        }
        let model = ShimuAppModel.live()
        _appModel = State(initialValue: model)
        model.startAppearanceFollowing()
        Task { @MainActor in
            await model.restoreWallpaperLibraryIfNeeded()
        }

        #if DEBUG
        if ShimuUITestConfiguration.isEnabled {
            Task { @MainActor in
                await Task.yield()
                ShimuUITestWindowController.shared.show(appModel: model)
            }
        }
        #endif
    }

    /// Unit-test hosts and UI-test scenarios must not copy the user's real preferences.
    private static var shouldMigrateSandboxPreferences: Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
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
        MenuBarExtra("时幕", systemImage: "photo.on.rectangle") {
            MenuBarRootView()
                .environment(appModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            AppSettingsView()
        }
    }
}
