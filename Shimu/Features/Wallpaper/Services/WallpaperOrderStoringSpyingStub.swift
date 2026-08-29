import Foundation

#if DEBUG
@MainActor
final class WallpaperOrderStoringSpyingStub: WallpaperOrderStoring {
    struct SaveCall: Equatable {
        let fileNames: [String]
        let folderURL: URL
    }

    var ordersByFolderPath: [String: [String]] = [:]
    private(set) var loadedFolderURLs: [URL] = []
    private(set) var saveCalls: [SaveCall] = []

    func loadOrder(for folderURL: URL) -> [String]? {
        loadedFolderURLs.append(folderURL)
        return ordersByFolderPath[folderURL.standardizedFileURL.path]
    }

    func saveOrder(_ fileNames: [String], for folderURL: URL) {
        let standardizedFolderURL = folderURL.standardizedFileURL
        ordersByFolderPath[standardizedFolderURL.path] = fileNames
        saveCalls.append(SaveCall(fileNames: fileNames, folderURL: standardizedFolderURL))
    }
}
#endif
