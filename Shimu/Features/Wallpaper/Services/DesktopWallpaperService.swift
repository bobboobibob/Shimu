import Foundation

@MainActor
final class DesktopWallpaperService: DesktopWallpaperApplying {
    private let client: any DesktopWallpaperClient

    init(client: any DesktopWallpaperClient) {
        self.client = client
    }

    func applyWallpaper(at imageURL: URL) async -> DesktopWallpaperApplyResult {
        let screenIDs = client.activeScreenIDs()
        guard !screenIDs.isEmpty else { return .noScreens }

        var snapshots: [DesktopWallpaperSnapshot] = []
        for screenID in screenIDs {
            do {
                snapshots.append(try client.snapshot(for: screenID))
            } catch {
                return .snapshotFailed(screenID: screenID)
            }
        }

        var changedSnapshots: [DesktopWallpaperSnapshot] = []
        for snapshot in snapshots {
            do {
                try client.setWallpaper(imageURL, for: snapshot.screenID, options: snapshot.options)
                changedSnapshots.append(snapshot)
            } catch {
                let rollbackFailures = restore(changedSnapshots.reversed())
                guard rollbackFailures.isEmpty else {
                    return .rollbackPartiallyFailed(
                        applyScreenID: snapshot.screenID,
                        rollbackScreenIDs: rollbackFailures
                    )
                }
                return .applyFailed(screenID: snapshot.screenID)
            }
        }

        return .success
    }

    private func restore<S: Sequence>(_ snapshots: S) -> [UInt32]
    where S.Element == DesktopWallpaperSnapshot {
        var failedScreenIDs: [UInt32] = []
        for snapshot in snapshots {
            do {
                try client.setWallpaper(
                    snapshot.wallpaperURL,
                    for: snapshot.screenID,
                    options: snapshot.options
                )
            } catch {
                failedScreenIDs.append(snapshot.screenID)
            }
        }
        return failedScreenIDs
    }
}
