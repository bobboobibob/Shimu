import SwiftUI

struct DesktopSceneEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ShimuAppModel.self) private var appModel
    @State private var draft: DesktopSceneDraft
    @FocusState private var isNameFocused: Bool

    init(draft: DesktopSceneDraft) {
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("组合名称", text: $draft.name)
                    .focused($isNameFocused)
                    .accessibilityIdentifier("scene.editor.name")

                LabeledContent("名称长度") {
                    Text("\(draft.normalizedName.count)/40")
                        .foregroundStyle(.primary)
                }

                if !draft.isValid {
                    Text("名称去除首尾空白后需要 1 到 40 个字符。")
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                Picker("系统外观", selection: $draft.appearance) {
                    ForEach(SystemAppearanceMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.systemImage)
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent("壁纸") {
                    Text(draft.wallpaperDisplayName)
                        .foregroundStyle(.primary)
                }

                if let error = appModel.desktopSceneStoreError {
                    Text(error.message)
                        .font(.callout)
                        .foregroundStyle(.primary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(draft.originalScene == nil ? "新建组合" : "编辑组合")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: dismiss.callAsFunction)
                        .accessibilityIdentifier("scene.editor.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(!draft.isValid)
                        .accessibilityIdentifier("scene.editor.save")
                }
            }
        }
        .frame(
            minWidth: 380,
            idealWidth: 420,
            maxWidth: 520,
            minHeight: 280,
            idealHeight: 340,
            maxHeight: 520
        )
        .onAppear(perform: focusNameFieldIfNeeded)
    }

    private func save() {
        Task { @MainActor in
            if await appModel.saveDesktopSceneDraft(draft) {
                dismiss()
            }
        }
    }

    private func focusNameFieldIfNeeded() {
        #if DEBUG
        guard !ShimuUITestConfiguration.isEnabled else { return }
        #endif
        isNameFocused = true
    }
}
