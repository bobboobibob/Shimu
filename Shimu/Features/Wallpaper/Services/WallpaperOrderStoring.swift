import Foundation

@MainActor
protocol WallpaperOrderStoring: AnyObject {
    func loadOrder(for folderURL: URL) -> [String]?
    func saveOrder(_ fileNames: [String], for folderURL: URL)
}
