import SwiftUI

@main
struct ShimuApp: App {
    @State private var appModel = ShimuAppModel.live()

    var body: some Scene {
        MenuBarExtra("时幕", systemImage: "photo.on.rectangle") {
            MenuBarRootView()
                .environment(appModel)
        }
        .menuBarExtraStyle(.window)
    }
}
