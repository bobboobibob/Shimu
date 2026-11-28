import SwiftUI

struct MenuBarWindowAccessor: NSViewRepresentable {
    let box: MenuBarWindowBox

    func makeNSView(context: Context) -> MenuBarWindowObservingView {
        let view = MenuBarWindowObservingView()
        view.box = box
        return view
    }

    func updateNSView(_ view: MenuBarWindowObservingView, context: Context) {
        view.box = box
        if let window = view.window { box.window = window }
    }
}
