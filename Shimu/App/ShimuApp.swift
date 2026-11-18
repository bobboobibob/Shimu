import SwiftUI

@main
struct ShimuApp: App {
    @State private var appModel: ShimuAppModel

    init() {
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
