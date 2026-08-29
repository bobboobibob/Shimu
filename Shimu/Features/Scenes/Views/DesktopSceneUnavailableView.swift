import SwiftUI

struct DesktopSceneUnavailableView: View {
    var body: some View {
        Image(systemName: "photo.badge.exclamationmark")
            .font(.title3)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}
