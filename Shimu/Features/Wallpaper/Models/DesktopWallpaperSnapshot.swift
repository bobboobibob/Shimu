import AppKit
import Foundation

struct DesktopWallpaperSnapshot {
    let screenID: UInt32
    let wallpaperURL: URL
    let options: [NSWorkspace.DesktopImageOptionKey: Any]
}

#if DEBUG
extension DesktopWallpaperSnapshot {
    static func fixture(
        screenID: UInt32,
        wallpaperURL: URL,
        allowsClipping: Bool = true
    ) -> DesktopWallpaperSnapshot {
        DesktopWallpaperSnapshot(
            screenID: screenID,
            wallpaperURL: wallpaperURL,
            options: [.allowClipping: allowsClipping]
        )
    }
}
#endif
