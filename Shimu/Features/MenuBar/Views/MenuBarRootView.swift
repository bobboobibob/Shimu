import SwiftUI

struct MenuBarRootView: View {
    @Environment(ShimuAppModel.self) private var appModel

    var body: some View {
        @Bindable var appModel = appModel

        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Label("时幕", systemImage: "photo.on.rectangle")
                    .font(.title2)
                    .bold()
                    .accessibilityIdentifier("shimu.root")

                Text("从自己的图库快速切换桌面壁纸")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)

            DesktopSceneSection()
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            SystemAppearanceControl()
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

            Divider()

            WallpaperLibraryView()
        }
        .frame(width: 420)
        .frame(minHeight: 560, idealHeight: 620, maxHeight: 720)
        .alert(
            appModel.presentedError?.title ?? "无法应用壁纸",
            isPresented: $appModel.isPresentingError
        ) { } message: {
            Text(appModel.presentedError?.message ?? "")
        }
    }
}
