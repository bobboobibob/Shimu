import SwiftUI

struct MenuBarNavigationBar: View {
    @Binding var selection: MenuBarSection

    var body: some View {
        Picker("内容", selection: $selection) {
            ForEach(MenuBarSection.allCases) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
                    .accessibilityIdentifier("menubar.section.\(section.rawValue)")
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .accessibilityIdentifier("menubar.section.picker")
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
