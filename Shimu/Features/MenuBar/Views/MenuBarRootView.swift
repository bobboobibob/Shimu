import SwiftUI
import UniformTypeIdentifiers

struct MenuBarRootView: View {
    @Environment(ShimuAppModel.self) private var appModel
    @State private var selectedSection: MenuBarSection = .wallpapers
    @State private var isFolderImporterPresented = false
    @State private var isSingleImageImporterPresented = false

    var body: some View {
        @Bindable var appModel = appModel

        VStack(spacing: 0) {
            MenuBarHeaderView()

            SystemAppearanceFeedbackView()

            Divider()

            MenuBarNavigationBar(
                selection: $selectedSection,
                chooseFolder: presentFolderImporter,
                chooseSingleImage: presentSingleImageImporter
            )

            Group {
                switch selectedSection {
                case .wallpapers:
                    WallpaperLibraryView(chooseFolder: presentFolderImporter)
                case .scenes:
                    DesktopSceneSection(selectedSection: $selectedSection)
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
        .fileImporter(
            isPresented: $isFolderImporterPresented,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false,
            onCompletion: handleFolderSelection
        )
        .fileDialogMessage("选择一个存放壁纸的文件夹")
        .fileDialogConfirmationLabel("选择壁纸文件夹")
        .fileImporter(
            isPresented: $isSingleImageImporterPresented,
            allowedContentTypes: [.jpeg, .png, .heic],
            allowsMultipleSelection: false,
            onCompletion: handleSingleImageSelection
        )
        .fileDialogMessage("选择一张要设为桌面壁纸的图片")
        .fileDialogConfirmationLabel("使用这张图片")
    }

    private func presentFolderImporter() {
        isFolderImporterPresented = true
    }

    private func presentSingleImageImporter() {
        isSingleImageImporterPresented = true
    }

    private func handleFolderSelection(_ result: Result<[URL], any Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                appModel.presentFileSelectionError(for: CocoaError(.fileReadUnknown))
                return
            }
            Task { @MainActor in
                await appModel.selectWallpaperFolder(at: url)
                selectedSection = .wallpapers
            }
        case .failure(let error):
            appModel.presentFileSelectionError(for: error)
        }
    }

    private func handleSingleImageSelection(_ result: Result<[URL], any Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                appModel.presentFileSelectionError(for: CocoaError(.fileReadUnknown))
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
