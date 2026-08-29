import SwiftUI

struct MenuBarRootView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var selectedSection: MenuBarSection = .wallpapers

    var body: some View {
        @Bindable var appModel = appModel

        VStack(spacing: 0) {
            MenuBarHeaderView()

            SystemAppearanceFeedbackView()

            Divider()

            MenuBarNavigationBar(selection: $selectedSection)

            Group {
                switch selectedSection {
                case .wallpapers:
                    WallpaperLibraryView()
                case .scenes:
                    DesktopSceneSection()
                        .padding(12)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            MenuBarFooterView()
        }
        .frame(width: 336)
        .frame(minHeight: 420, idealHeight: 500, maxHeight: 620)
        .alert(
            appModel.presentedError?.title ?? "无法应用壁纸",
            isPresented: $appModel.isPresentingError
        ) { } message: {
            Text(appModel.presentedError?.message ?? "")
        }
        .sheet(item: $appModel.desktopSceneDraft, content: DesktopSceneEditorView.init)
    }
}
