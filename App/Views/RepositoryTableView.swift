import GitNestCore
import SwiftUI

struct RepositoryTableView: View {
    @Bindable var model: AppModel

    var body: some View {
        Table(of: CopyRow.self, selection: $model.selectedCopyID) {
            TableColumn(String(localized: "Name")) { row in
                HStack(spacing: 6) {
                    if row.copy.isLinkedWorktree {
                        Image(systemName: "arrow.triangle.branch")
                            .foregroundStyle(.secondary)
                    }
                    Text(row.copy.name)
                    if model.favorites.contains(row.copy.path) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption)
                    }
                    if row.copy.availability != .available {
                        Image(systemName: "questionmark.folder")
                            .foregroundStyle(.orange)
                    }
                }
            }
            TableColumn(String(localized: "Branch")) { row in
                Text(row.copy.branchLabel)
                    .foregroundStyle(row.copy.isDetached ? .orange : .primary)
            }
            .width(min: 80, ideal: 120)
            TableColumn(String(localized: "Changes")) { row in
                Text(changeLabel(row.copy))
                    .monospacedDigit()
            }
            .width(min: 70, ideal: 90)
            TableColumn(String(localized: "Ahead/Behind")) { row in
                Text(aheadBehindLabel(row.copy))
                    .monospacedDigit()
                    .help(aheadBehindHelp(row.copy))
            }
            .width(min: 90, ideal: 110)
            TableColumn(String(localized: "Last Commit")) { row in
                Text(lastCommitLabel(row.copy))
                    .foregroundStyle(.secondary)
            }
            .width(min: 90, ideal: 130)
        } rows: {
            ForEach(model.visibleGroups) { group in
                if group.workingCopies.count == 1, let copy = group.workingCopies.first {
                    TableRow(CopyRow(copy: copy))
                } else {
                    DisclosureTableRow(CopyRow(copy: group.primary ?? group.workingCopies[0])) {
                        ForEach(group.workingCopies.filter { $0.id != group.primary?.id }) { copy in
                            TableRow(CopyRow(copy: copy))
                        }
                    }
                }
            }
        }
        .contextMenu(forSelectionType: String.self) { ids in
            if let id = ids.first, let copy = model.snapshot.workingCopies.first(where: { $0.id == id }) {
                Button(String(localized: "Reveal in Finder")) { model.reveal(copy) }
                    .disabled(model.isDemo)
                Button(String(localized: "Copy Path")) { model.copyPath(copy) }
                    .disabled(model.isDemo)
                Button(String(localized: "Copy Branch")) { model.copyBranch(copy) }
                    .disabled(model.isDemo)
                Button(model.favorites.contains(copy.path) ? String(localized: "Remove Favorite") : String(localized: "Add Favorite")) {
                    model.toggleFavorite(copy)
                }
            }
        }
        .overlay {
            if model.visibleGroups.isEmpty {
                ContentUnavailableView(
                    String(localized: "Nothing to show"),
                    systemImage: "tray",
                    description: Text(String(localized: "Add a folder or change the filter."))
                )
            }
        }
    }

    private func changeLabel(_ copy: WorkingCopy) -> String {
        if copy.availability != .available { return "—" }
        if copy.summary.conflictCount > 0 { return "\(copy.summary.uniquePathCount) !" }
        return copy.summary.uniquePathCount == 0 ? "—" : "\(copy.summary.uniquePathCount)"
    }

    private func aheadBehindLabel(_ copy: WorkingCopy) -> String {
        guard let ab = copy.aheadBehind else {
            return copy.hasMissingUpstream ? String(localized: "No upstream") : "—"
        }
        return "↑\(ab.ahead) ↓\(ab.behind)"
    }

    private func aheadBehindHelp(_ copy: WorkingCopy) -> String {
        if let ab = copy.aheadBehind {
            return String(localized: "Compared with local \(ab.comparedTo). GitNest does not fetch.")
        }
        return String(localized: "No local remote-tracking branch.")
    }

    private func lastCommitLabel(_ copy: WorkingCopy) -> String {
        guard let date = copy.lastCommit?.committedAt else { return "—" }
        return date.formatted(.relative(presentation: .named))
    }
}

private struct CopyRow: Identifiable, Hashable {
    var id: String { copy.id }
    var copy: WorkingCopy
}
