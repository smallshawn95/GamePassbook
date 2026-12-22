import SwiftUI

/// 切換 App 的語言。重新打開 App 才會生效，所以選好後會提醒使用者。
struct LanguageSection: View {
    @State private var selection = AppLanguage.selected()
    @State private var isShowingRestartAlert = false

    private var needsRestart: Bool { selection != .current }

    var body: some View {
        Section {
            Picker(selection: $selection) {
                ForEach(AppLanguage.allCases) { language in
                    Text(verbatim: language.name).tag(language)
                }
            } label: {
                Label("settings.language", systemImage: "globe")
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.language")
        } footer: {
            if needsRestart {
                Text("settings.language.restart \(selection.name)")
            }
        }
        .onChange(of: selection) { _, language in
            language.select()
            isShowingRestartAlert = needsRestart
        }
        .alert("settings.language.alert.title", isPresented: $isShowingRestartAlert) {
            Button("common.ok") {}
        } message: {
            Text("settings.language.restart \(selection.name)")
        }
    }
}

#Preview {
    List { LanguageSection() }
}
