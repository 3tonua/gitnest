import Foundation

public enum RepositoryQuery: Sendable {
    public static func visibleGroups(
        in snapshot: ScanSnapshot,
        filter: SidebarFilter,
        search: String,
        favorites: Set<String>,
        roots: [ScanRoot],
        sort: SortOrder
    ) -> [RepositoryGroup] {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var groups = snapshot.groups.compactMap { group -> RepositoryGroup? in
            let copies = group.workingCopies.filter { copy in
                matches(copy, group: group, filter: filter, favorites: favorites, roots: roots)
                    && matchesSearch(copy, group: group, needle: needle)
            }
            guard !copies.isEmpty else { return nil }
            var filtered = group
            filtered.workingCopies = sortCopies(copies, order: sort)
            return filtered
        }
        groups.sort { lhs, rhs in
            compare(lhs.primary, rhs.primary, order: sort)
        }
        return groups
    }

    public static func matches(
        _ copy: WorkingCopy,
        group: RepositoryGroup,
        filter: SidebarFilter,
        favorites: Set<String>,
        roots: [ScanRoot]
    ) -> Bool {
        switch filter {
        case .all:
            return true
        case .needsAttention:
            return copy.needsAttention
        case .uncommitted:
            return copy.isUncommitted
        case .unpushed:
            return copy.isUnpushed
        case .worktrees:
            return group.hasMultipleWorkingCopies || copy.isLinkedWorktree
        case .favorites:
            return favorites.contains(copy.path) || favorites.contains(group.commonGitDir)
        case .fileOverlaps:
            return !group.fileOverlaps.isEmpty
        case .root(let id):
            guard let root = roots.first(where: { $0.id == id }) else { return false }
            return copy.path == root.path || copy.path.hasPrefix(root.path.hasSuffix("/") ? root.path : root.path + "/")
        }
    }

    public static func matchesSearch(_ copy: WorkingCopy, group: RepositoryGroup, needle: String) -> Bool {
        guard !needle.isEmpty else { return true }
        if copy.name.lowercased().contains(needle) { return true }
        if copy.path.lowercased().contains(needle) { return true }
        if copy.branchLabel.lowercased().contains(needle) { return true }
        if group.displayName.lowercased().contains(needle) { return true }
        if copy.changes.contains(where: { $0.path.lowercased().contains(needle) }) { return true }
        return false
    }

    public static func fileOverlaps(in copies: [WorkingCopy]) -> [FileOverlap] {
        var map: [String: Set<String>] = [:]
        for copy in copies {
            for change in copy.changes {
                map[change.path, default: []].insert(copy.path)
            }
        }
        return map
            .filter { $0.value.count > 1 }
            .map { FileOverlap(path: $0.key, worktreePaths: $0.value.sorted()) }
            .sorted { $0.path < $1.path }
    }

    private static func sortCopies(_ copies: [WorkingCopy], order: SortOrder) -> [WorkingCopy] {
        copies.sorted { compare($0, $1, order: order) }
    }

    private static func compare(_ lhs: WorkingCopy?, _ rhs: WorkingCopy?, order: SortOrder) -> Bool {
        guard let lhs, let rhs else { return lhs != nil }
        let ascending = order.ascending
        let result: ComparisonResult
        switch order.column {
        case .name:
            result = lhs.name.localizedStandardCompare(rhs.name)
        case .branch:
            result = lhs.branchLabel.localizedStandardCompare(rhs.branchLabel)
        case .changes:
            result = compareInts(lhs.summary.uniquePathCount, rhs.summary.uniquePathCount)
        case .aheadBehind:
            result = compareInts(lhs.aheadBehind?.ahead ?? -1, rhs.aheadBehind?.ahead ?? -1)
        case .lastCommit:
            let left = lhs.lastCommit?.committedAt ?? .distantPast
            let right = rhs.lastCommit?.committedAt ?? .distantPast
            result = left == right ? .orderedSame : (left < right ? .orderedAscending : .orderedDescending)
        }
        if result == .orderedSame {
            return lhs.path < rhs.path
        }
        return ascending ? result == .orderedAscending : result == .orderedDescending
    }

    private static func compareInts(_ lhs: Int, _ rhs: Int) -> ComparisonResult {
        if lhs == rhs { return .orderedSame }
        return lhs < rhs ? .orderedAscending : .orderedDescending
    }
}
