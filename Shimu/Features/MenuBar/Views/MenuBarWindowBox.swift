import AppKit

/// The menu bar window is owned by SwiftUI and may be recreated between presentations.
@MainActor
final class MenuBarWindowBox {
    weak var window: NSWindow?
}
