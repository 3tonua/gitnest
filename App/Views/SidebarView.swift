import GitNestCore
import SwiftUI

struct SidebarView: View {
    @Bindable var model: AppModel

    var body: some View {
        List(selection: filterBinding) {
            Section(String(localized: "Library")) {
                sidebarRow(.all, title: String(localized: "All"), systemImage: "tray.full")
                sidebarRow(.needsAttention, title: String(localized: "Needs Attention"), systemImage: "exclamationmark.circle")
                sidebarRow(.uncommitted, title: String(localized: "Uncommitted"), systemImage: "pencil")
                sidebarRow(.unpushed, title: String(localized: "Unpushed"), systemImage: "arrow.up.circle")
                sidebarRow(.worktrees, title: String(localized: "Worktrees"), systemImage: "arrow.triangle.branch")
                sidebarRow(.favorites, title: String(localized: "Favorites"), systemImage: "star")
                sidebarRow(.fileOverlaps, title: String(localized: "File Overlaps"), systemImage: "square.on.square")
            }
            Section(String(localized: "Folders")) {
                ForEach(model.roots) { root in
                    Label(root.displayName, systemImage: "folder")
                        .tag(SidebarFilter.root(root.id))
                        .contextMenu {
                            if !model.isDemo {
                                Button(String(localized: "Remove Folder"), role: .destructive) {
                                    model.removeRoot(root)
                                }
                            }
                        }
                }
                if model.roots.isEmpty {
                    Text(String(localized: "No folders yet"))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var filterBinding: Binding<SidebarFilter?> {
        Binding(
            get: { model.filter },
            set: { if let value = $0 { model.filter = value } }
        )
    }

    private func sidebarRow(_ filter: SidebarFilter, title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .tag(filter)
    }
}
