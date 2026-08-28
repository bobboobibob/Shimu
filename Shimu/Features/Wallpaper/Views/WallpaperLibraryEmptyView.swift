import SwiftUI

struct WallpaperLibraryEmptyView: View {
    let title: String
    let systemImage: String
    let message: String
    @Binding var isFolderImporterPresented: Bool

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        } actions: {
            Button("选择壁纸文件夹", systemImage: "folder.badge.plus") {
                isFolderImporterPresented = true
            }
            .frame(minHeight: 44)
        }
    }
}

