import CoreGraphics
import Foundation

enum DesktopScenePreviewResult {
    case available(image: CGImage, refreshedBookmark: Data?)
    case unavailable
}

