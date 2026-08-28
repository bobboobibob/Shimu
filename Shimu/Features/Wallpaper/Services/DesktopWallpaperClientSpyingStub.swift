import AppKit
import Foundation

#if DEBUG
@MainActor
final class DesktopWallpaperClientSpyingStub: DesktopWallpaperClient {
    struct SetCall {
        let imageURL: URL
        let screenID: UInt32
        let options: [NSWorkspace.DesktopImageOptionKey: Any]
    }

    var activeScreenIDsToReturn: [UInt32] = []
    var snapshotsByScreenID: [UInt32: DesktopWallpaperSnapshot] = [:]
    var snapshotFailureScreenIDs: Set<UInt32> = []
    var setFailureCallIndices: Set<Int> = []

    private(set) var snapshotCalls: [UInt32] = []
    private(set) var setCalls: [SetCall] = []

    func activeScreenIDs() -> [UInt32] {
        activeScreenIDsToReturn
    }

    func snapshot(for screenID: UInt32) throws -> DesktopWallpaperSnapshot {
        snapshotCalls.append(screenID)
        guard !snapshotFailureScreenIDs.contains(screenID),
              let snapshot = snapshotsByScreenID[screenID]
        else {
            throw DesktopWallpaperClientError.injectedFailure
        }
        return snapshot
    }

    func setWallpaper(
        _ imageURL: URL,
        for screenID: UInt32,
        options: [NSWorkspace.DesktopImageOptionKey: Any]
    ) throws {
        let callIndex = setCalls.count
        setCalls.append(SetCall(imageURL: imageURL, screenID: screenID, options: options))
        if setFailureCallIndices.contains(callIndex) {
            throw DesktopWallpaperClientError.injectedFailure
        }
    }
}
#endif
