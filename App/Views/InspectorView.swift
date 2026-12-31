import GitNestCore
import SwiftUI

struct InspectorView: View {
    @Bindable var model: AppModel

    var body: some View {
        if let copy = model.selectedCopy {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(copy)
                    if copy.availability != .available {
                        Text(copy.errorMessage ?? String(localized: "This working copy is unavailable."))
                            .foregroundStyle(.orange)
                    }
                    changeSection(String(localized: "Conflicts"), files: copy.changes.filter(\.isConflict))
                    changeSection(String(localized: "Staged"), files: copy.changes.filter(\.isStaged))
                    changeSection(String(localized: "Modified"), files: copy.changes.filter(\.isUnstaged))
                    changeSection(String(localized: "Untracked"), files: copy.changes.filter(\.isUntracked))
                    commitSection(copy)
                    worktreeSection
                    overlapSection
                    actionSection(copy)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            ContentUnavailableView(
                String(localized: "No Selection"),
                systemImage: "sidebar.right",
                description: Text(String(localized: "Select a working copy to inspect unfinished work."))
            )
        }
    }

    private func header(_ copy: WorkingCopy) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(copy.name).font(.title2.weight(.semibold))
            Text(copy.path)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            HStack {
                Text(copy.branchLabel)
                if copy.isLinkedWorktree {
                    Text(String(localized: "Linked worktree"))
                        .foregroundStyle(.secondary)
                }
            }
            .font(.callout)
        }
    }

    private func changeSection(_ title: String, files: [FileChange]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            if files.isEmpty {
                Text(String(localized: "None")).foregroundStyle(.secondary)
            } else {
                ForEach(files) { file in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(file.path).font(.body.monospaced())
                        if let original = file.originalPath {
                            Text(String(localized: "Renamed from \(original)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func commitSection(_ copy: WorkingCopy) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(localized: "Last Commit")).font(.headline)
            if let commit = copy.lastCommit {
                Text(commit.subject)
                Text(commit.committedAt.formatted(date: .abbreviated, time: .shortened))
                    .foregroundStyle(.secondary)
                Text(String(commit.oid.prefix(10)))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            } else {
                Text(copy.isEmptyRepository ? String(localized: "Empty repository") : String(localized: "None"))
                    .foregroundStyle(.secondary)
            }
            Text(String(localized: "Upstream")).font(.headline).padding(.top, 8)
            if let upstream = copy.upstream, let ab = copy.aheadBehind {
                Text(upstream)
                Text(String(localized: "↑\(ab.ahead) ↓\(ab.behind) versus local \(ab.comparedTo)"))
                    .foregroundStyle(.secondary)
                Text(String(localized: "GitNest does not fetch. These counts use the last local remote-tracking ref."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if copy.hasMissingUpstream {
                Text(String(localized: "No upstream configured."))
                    .foregroundStyle(.secondary)
            } else {
                Text("—").foregroundStyle(.secondary)
            }
            if let origin = copy.origin {
                Text(String(localized: "Origin")).font(.headline).padding(.top, 8)
                Text(origin.displayURL)
                    .font(.caption)
                    .textSelection(.enabled)
            }
        }
    }

    @ViewBuilder
    private var worktreeSection: some View {
        if let group = model.selectedGroup, group.worktrees.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "Worktrees")).font(.headline)
                ForEach(group.worktrees) { worktree in
                    HStack {
                        Text(worktree.path).font(.caption)
                        if !worktree.isAvailable {
                            Text(String(localized: "Unavailable")).foregroundStyle(.orange)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var overlapSection: some View {
        if let group = model.selectedGroup, !group.fileOverlaps.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "File Overlaps")).font(.headline)
                Text(String(localized: "The same path changed in more than one working copy. This is a file overlap, not a proven conflict."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(group.fileOverlaps) { overlap in
                    Text(overlap.path).font(.body.monospaced())
                }
            }
        }
    }

    private func actionSection(_ copy: WorkingCopy) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Actions")).font(.headline)
            Button(String(localized: "Reveal in Finder")) { model.reveal(copy) }
                .disabled(model.isDemo)
            Button(String(localized: "Open in Editor")) { model.openInEditor(copy) }
                .disabled(model.isDemo)
            Button(String(localized: "Copy Path")) { model.copyPath(copy) }
                .disabled(model.isDemo)
            Button(String(localized: "Copy Branch")) { model.copyBranch(copy) }
                .disabled(model.isDemo)
            Button(model.favorites.contains(copy.path) ? String(localized: "Remove Favorite") : String(localized: "Add Favorite")) {
                model.toggleFavorite(copy)
            }
            if copy.origin?.githubHTTPSURL != nil {
                Button(String(localized: "Open GitHub Page")) { model.openGitHub(copy) }
                    .disabled(model.isDemo)
            }
        }
    }
}
