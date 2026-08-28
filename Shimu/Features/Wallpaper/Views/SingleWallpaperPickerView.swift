import SwiftUI

struct SingleWallpaperPickerView: View {
    @Binding var isImporterPresented: Bool

    var body: some View {
        Button(
            "选择单张图片",
            systemImage: "photo.badge.plus",
            action: presentImporter
        )
    }

    private func presentImporter() {
        isImporterPresented = true
    }
}
