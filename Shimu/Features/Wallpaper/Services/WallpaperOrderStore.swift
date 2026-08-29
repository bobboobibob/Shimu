import Foundation

@MainActor
final class WallpaperOrderStore: WallpaperOrderStoring {
    private let defaults: UserDefaults
    private let key = "wallpaperOrder.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadOrder(for folderURL: URL) -> [String]? {
        guard let orders = defaults.object(forKey: key) as? [String: [String]] else {
            return nil
        }
        return orders[folderKey(for: folderURL)]
    }

    func saveOrder(_ fileNames: [String], for folderURL: URL) {
        var orders = defaults.object(forKey: key) as? [String: [String]] ?? [:]
        var seenFileNames: Set<String> = []
        orders[folderKey(for: folderURL)] = fileNames.filter {
            seenFileNames.insert($0).inserted
        }
        defaults.set(orders, forKey: key)
    }

    private func folderKey(for folderURL: URL) -> String {
        folderURL.standardizedFileURL.path
    }
}
