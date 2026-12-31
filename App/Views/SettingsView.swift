import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            Section(String(localized: "Scan")) {
                Stepper(value: $model.scanDepth, in: 1...12) {
                    Text(String(localized: "Folder depth: \(model.scanDepth)"))
                }
                .disabled(model.isDemo)
                .onChange(of: model.scanDepth) { _, _ in model.persist() }
            }
            Section(String(localized: "Menu Bar")) {
                Toggle(String(localized: "Show menu bar summary"), isOn: $model.showMenuBar)
                    .onChange(of: model.showMenuBar) { _, _ in model.persist() }
            }
            Section(String(localized: "Editor")) {
                HStack {
                    Text(model.editorAppPath.isEmpty ? String(localized: "System default") : model.editorAppPath)
                        .lineLimit(1)
                    Spacer()
                    Button(String(localized: "Choose…")) { model.chooseEditor() }
                        .disabled(model.isDemo)
                }
            }
            Section(String(localized: "About")) {
                LabeledContent(String(localized: "Version"), value: AppRuntime.versionString)
                Link(String(localized: "GitHub"), destination: AppRuntime.githubURL)
                Text(String(localized: "GitNest is read-only. It never commits, checks out, pulls, pushes or deletes worktrees."))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 360)
        .padding()
    }
}
