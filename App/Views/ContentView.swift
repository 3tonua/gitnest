import GitNestCore
import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 280)
        } content: {
            RepositoryTableView(model: model)
                .navigationSplitViewColumnWidth(min: 420, ideal: 520)
        } detail: {
            InspectorView(model: model)
                .navigationSplitViewColumnWidth(min: 240, ideal: 280)
        }
        .navigationTitle(model.isDemo ? String(localized: "GitNest Demo") : "GitNest")
        .toolbar { toolbar }
        .searchable(text: $model.search, prompt: String(localized: "Repository, branch or path"))
        .safeAreaInset(edge: .bottom) { statusBar }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            if model.isDemo {
                Text(String(localized: "Demo"))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.yellow.opacity(0.25), in: Capsule())
            }
            Button {
                model.addRoot()
            } label: {
                Label(String(localized: "Add Folder"), systemImage: "folder.badge.plus")
            }
            .disabled(model.isDemo)
            Button {
                model.refresh()
            } label: {
                Label(String(localized: "Refresh"), systemImage: "arrow.clockwise")
            }
            .keyboardShortcut("r", modifiers: .command)
            if model.isScanning {
                Button(String(localized: "Cancel")) { model.cancelScan() }
            }
        }
    }

    private var statusBar: some View {
        HStack {
            if model.isScanning {
                ProgressView()
                    .controlSize(.small)
                Text(progressText)
            } else if let error = model.lastError {
                Text(error).foregroundStyle(.red)
            } else {
                Text(summaryText)
            }
            Spacer()
            Text(String(localized: "Ahead/behind compares local remote-tracking refs. GitNest does not fetch."))
                .foregroundStyle(.secondary)
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private var progressText: String {
        if model.progress.totalWorkingCopies == 0 {
            return String(localized: "Looking for repositories…")
        }
        return String(localized: "Inspected \(model.progress.inspectedWorkingCopies) of \(model.progress.totalWorkingCopies)")
    }

    private var summaryText: String {
        let copies = model.snapshot.workingCopies.count
        let attention = model.attentionCount
        if copies == 0 {
            return model.roots.isEmpty
                ? String(localized: "Choose a folder to find unfinished Git work.")
                : String(localized: "No repositories found in the selected folders.")
        }
        return String(localized: "\(copies) working copies · \(attention) need attention")
    }
}
