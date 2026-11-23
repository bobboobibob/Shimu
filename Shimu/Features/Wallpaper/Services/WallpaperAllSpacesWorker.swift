import Foundation

/// Applies the wallpaper WallpaperAgent just recorded to every Space: rewrite the store, restart the agent,
/// then re-read the store to confirm the agent kept it. Runs off the main actor because it polls and sleeps.
nonisolated struct WallpaperAllSpacesWorker: Sendable {
    var storeURL: URL
    /// The untouched store is copied here once, before the first write ever made by 时幕.
    var backupURL: URL?
    var restarter: any WallpaperAgentRestarting
    var pollInterval: Duration = .milliseconds(200)
    /// How long to wait for WallpaperAgent to persist the wallpaper `NSWorkspace` just set.
    var recordTimeout: Duration = .seconds(3)
    var maxRestarts = 2

    static func live() -> WallpaperAllSpacesWorker {
        let support = URL.homeDirectory.appending(path: "Library/Application Support")
        return WallpaperAllSpacesWorker(
            storeURL: support.appending(path: "com.apple.wallpaper/Store/Index.plist"),
            backupURL: support.appending(path: "Shimu/Backups/wallpaper-store-original/Index.plist"),
            restarter: LiveWallpaperAgentRestarter()
        )
    }

    @concurrent
    func apply(imageURL: URL) async -> WallpaperAllSpacesResult {
        var updatedEntries = 0
        for restartCount in 0...maxRestarts {
            await restarter.waitUntilRestartAllowed()
            guard let outcome = await recordedFanOut(for: imageURL) else { return .storeUnavailable }

            switch outcome {
            case .unrecognizedFormat:
                return .unrecognizedFormat
            case .wallpaperNotRecorded:
                return .wallpaperNotRecorded
            case .alreadyApplied:
                return restartCount == 0 ? .alreadyApplied : .applied(updatedEntries: updatedEntries)
            case .updated(let storeData, let entries):
                // The agent overwrote every write we made; stop instead of restarting it in a loop.
                guard restartCount < maxRestarts else { return .notPersisted }
                if updatedEntries == 0 { updatedEntries = entries }
                do {
                    try backUpStoreIfNeeded()
                    try storeData.write(to: storeURL, options: .atomic)
                } catch {
                    return .storeUnavailable
                }
                do {
                    try await restarter.restart()
                } catch {
                    return .restartFailed
                }
            }
        }
        return .notPersisted
    }

    private func recordedFanOut(for imageURL: URL) async -> WallpaperStoreFanOut.Outcome? {
        let clock = ContinuousClock()
        let deadline = clock.now + recordTimeout
        while true {
            guard let storeData = try? Data(contentsOf: storeURL) else { return nil }
            let outcome = WallpaperStoreFanOut.fanOut(storeData: storeData, imageURL: imageURL)
            guard outcome == .wallpaperNotRecorded, clock.now < deadline else { return outcome }
            do {
                try await Task.sleep(for: pollInterval)
            } catch {
                return outcome
            }
        }
    }

    private func backUpStoreIfNeeded() throws {
        guard let backupURL else { return }
        let fileManager = FileManager.default
        guard !fileManager.fileExists(atPath: backupURL.path) else { return }
        try fileManager.createDirectory(
            at: backupURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try fileManager.copyItem(at: storeURL, to: backupURL)
    }
}
