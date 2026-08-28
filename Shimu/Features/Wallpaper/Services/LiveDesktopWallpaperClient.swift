import AppKit
import Foundation

@MainActor
final class LiveDesktopWallpaperClient: DesktopWallpaperClient {
    private let workspace: NSWorkspace

    init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace
    }

    func activeScreenIDs() -> [UInt32] {
        NSScreen.screens.compactMap(Self.screenID(for:))
    }

    func snapshot(for screenID: UInt32) throws -> DesktopWallpaperSnapshot {
        guard let screen = screen(for: screenID) else {
            throw DesktopWallpaperClientError.screenUnavailable
        }
        guard let wallpaperURL = workspace.desktopImageURL(for: screen) else {
            throw DesktopWallpaperClientError.currentWallpaperUnavailable
        }

        return DesktopWallpaperSnapshot(
            screenID: screenID,
            wallpaperURL: wallpaperURL,
            options: workspace.desktopImageOptions(for: screen) ?? [:]
        )
    }

    func setWallpaper(
        _ imageURL: URL,
        for screenID: UInt32,
        options: [NSWorkspace.DesktopImageOptionKey: Any]
    ) throws {
        guard let screen = screen(for: screenID) else {
            throw DesktopWallpaperClientError.screenUnavailable
        }
        try workspace.setDesktopImageURL(imageURL, for: screen, options: options)
    }

    private func screen(for screenID: UInt32) -> NSScreen? {
        NSScreen.screens.first { Self.screenID(for: $0) == screenID }
    }

    private static func screenID(for screen: NSScreen) -> UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
    }
}
