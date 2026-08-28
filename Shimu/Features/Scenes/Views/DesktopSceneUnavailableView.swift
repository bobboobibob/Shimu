import SwiftUI

struct DesktopSceneUnavailableView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.title2)
                .accessibilityHidden(true)
            Text("图片不可用")
                .font(.callout)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

