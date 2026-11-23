import Foundation

/// After a successful write, also records the wallpaper for every Space in the background.
///
/// The wrapped applier changes the visible Spaces immediately and its result is returned without waiting.
/// Rapid changes are coalesced so only the latest wallpaper restarts WallpaperAgent. Wrap the outermost
/// applier: the Space-synchronization service re-applies through its inner applier, which must not
/// trigger a store rewrite on every Space switch.
@MainActor
final class AllSpacesDesktopWallpaperService: DesktopWallpaperApplying {
    private let wallpaper: any DesktopWallpaperApplying
    private let allSpaces: any WallpaperAllSpacesApplying
    private let isEnabled: @MainActor () -> Bool
    private let settleDelay: Duration

    private var pendingImageURL: URL?
    private var fanOutTask: Task<Void, Never>?
    private(set) var lastResult: WallpaperAllSpacesResult?

    init(
        wallpaper: any DesktopWallpaperApplying,
        allSpaces: any WallpaperAllSpacesApplying,
        isEnabled: @escaping @MainActor () -> Bool,
        settleDelay: Duration = .seconds(1)
    ) {
        self.wallpaper = wallpaper
        self.allSpaces = allSpaces
        self.isEnabled = isEnabled
        self.settleDelay = settleDelay
    }

    isolated deinit {
        fanOutTask?.cancel()
    }

    func applyWallpaper(at imageURL: URL) async -> DesktopWallpaperApplyResult {
        let result = await wallpaper.applyWallpaper(at: imageURL)
        if result == .success, isEnabled() {
            scheduleFanOut(for: imageURL)
        }
        return result
    }

    private func scheduleFanOut(for imageURL: URL) {
        pendingImageURL = imageURL
        guard fanOutTask == nil else { return }
        fanOutTask = Task { [weak self] in
            await self?.drainFanOuts()
        }
    }

    private func drainFanOuts() async {
        defer { fanOutTask = nil }
        while !Task.isCancelled {
            // Lets WallpaperAgent persist the visible change and absorbs bursts of selections.
            do {
                try await Task.sleep(for: settleDelay)
            } catch {
                return
            }
            guard let imageURL = pendingImageURL else { return }
            pendingImageURL = nil
            guard isEnabled() else { continue }
            lastResult = await allSpaces.applyToAllSpaces(imageURL: imageURL)
        }
    }

    #if DEBUG
    func waitForPendingFanOut() async {
        while let fanOutTask {
            await fanOutTask.value
        }
    }
    #endif
}
