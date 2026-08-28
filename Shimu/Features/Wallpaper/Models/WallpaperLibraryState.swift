enum WallpaperLibraryState: Equatable {
    case noFolder
    case loading
    case loaded(folderName: String, items: [WallpaperItem])
    case empty(folderName: String)
    case permissionLost(folderName: String?)
    case failed(WallpaperLibraryFailure)

    var folderName: String? {
        switch self {
        case .loaded(let folderName, _), .empty(let folderName):
            folderName
        case .permissionLost(let folderName):
            folderName
        case .noFolder, .loading, .failed:
            nil
        }
    }
}

