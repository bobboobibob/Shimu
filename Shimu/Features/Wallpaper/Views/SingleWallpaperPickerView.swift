import SwiftUI
import UniformTypeIdentifiers

struct SingleWallpaperPickerView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var isImporterPresented = false

    var body: some View {
        Button("选择壁纸", systemImage: "photo.badge.plus") {
            isImporterPresented = true
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .frame(minHeight: 44)
        .disabled(appModel.isApplyingWallpaper)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.jpeg, .png, .heic],
            allowsMultipleSelection: false,
            onCompletion: handleSelection
        )
        .fileDialogMessage("选择一张要设为桌面壁纸的图片")
        .fileDialogConfirmationLabel("使用这张图片")
    }

    private func handleSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                appModel.presentFileSelectionError(
                    for: CocoaError(.fileReadUnknown)
                )
                return
            }
            Task { @MainActor in
                await appModel.applyWallpaper(at: url)
            }
        case .failure(let error):
            appModel.presentFileSelectionError(for: error)
        }
    }
}
