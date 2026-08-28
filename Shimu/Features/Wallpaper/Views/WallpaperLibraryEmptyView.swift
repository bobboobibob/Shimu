import SwiftUI

struct WallpaperLibraryEmptyView: View {
    let title: String
    let systemImage: String
    let message: String
    @Binding var isFolderImporterPresented: Bool

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(title)
                .font(.headline)

            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("选择壁纸文件夹", systemImage: "folder.badge.plus") {
                isFolderImporterPresented = true
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("wallpaper.folder.choose.empty")
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
