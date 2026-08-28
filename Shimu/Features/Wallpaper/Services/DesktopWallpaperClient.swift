import AppKit
import Foundation

@MainActor
protocol DesktopWallpaperClient: AnyObject {
    func activeScreenIDs() -> [UInt32]
    func snapshot(for screenID: UInt32) throws -> DesktopWallpaperSnapshot
    func setWallpaper(
        _ imageURL: URL,
        for screenID: UInt32,
        options: [NSWorkspace.DesktopImageOptionKey: Any]
    ) throws
}
