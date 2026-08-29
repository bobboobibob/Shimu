import SwiftUI

struct MenuBarHeaderView: View {
    var body: some View {
        HStack(spacing: 12) {
            Label("时幕", systemImage: "photo.on.rectangle")
                .font(.headline)
                .accessibilityIdentifier("shimu.root")

            Spacer(minLength: 0)

            SystemAppearanceControl()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
