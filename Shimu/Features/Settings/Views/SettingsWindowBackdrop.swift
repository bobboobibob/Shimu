import SwiftUI

struct SettingsWindowBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Group {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else if #available(macOS 26.0, *) {
                let shape = RoundedRectangle(cornerRadius: 16)
                Color.clear
                    .glassEffect(.regular, in: shape)
                    .overlay {
                        // 匹配菜单面板玻璃的提亮效果，随系统外观调整。
                        shape.fill(Color(nsColor: .textBackgroundColor).opacity(0.08))
                            .blendMode(.plusLighter)
                    }
            } else {
                PopoverVisualEffectView()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct PopoverVisualEffectView: NSViewRepresentable {
        func makeNSView(context: Context) -> NSVisualEffectView {
            let view = NSVisualEffectView()
            updateNSView(view, context: context)
            return view
        }

        func updateNSView(_ view: NSVisualEffectView, context: Context) {
            view.material = .popover
            view.blendingMode = .behindWindow
            view.state = .followsWindowActiveState
            view.isEmphasized = false
        }
    }
}
