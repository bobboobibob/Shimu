import SwiftUI

struct MenuBarHeaderView: View {
    private static let markShape = RoundedRectangle(cornerRadius: 5, style: .continuous)

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image("ShimuMark")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 20, height: 20)
                    .clipShape(Self.markShape)
                    .overlay {
                        Self.markShape
                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                    }
                    .accessibilityHidden(true)

                Text("时幕")
                    .font(.title3.weight(.medium))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("shimu.root")

            Spacer(minLength: 0)

            SystemAppearanceControl()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}
