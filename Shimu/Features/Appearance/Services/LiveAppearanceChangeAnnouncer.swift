import SwiftUI

@MainActor
final class LiveAppearanceChangeAnnouncer: AppearanceChangeAnnouncing {
    func announce(_ mode: SystemAppearanceMode) {
        AccessibilityNotification.Announcement("已切换到\(mode.title)模式").post()
    }
}
