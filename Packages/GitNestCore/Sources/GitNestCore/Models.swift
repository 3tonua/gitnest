import Foundation

public struct ScanRoot: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var path: String
    public var bookmark: Data?

    public init(id: UUID = UUID(), path: String, bookmark: Data? = nil) {
        self.id = id
        self.path = path
        self.bookmark = bookmark
    }

    public var url: URL { URL(fileURLWithPath: path, isDirectory: true) }

    public var displayName: String {
        url.lastPathComponent.isEmpty ? path : url.lastPathComponent
    }
}

public struct StoredRoots: Hashable, Codable, Sendable {
    public var roots: [ScanRoot]
    public var favoritePaths: [String]
    public var scanDepth: Int

    public init(roots: [ScanRoot] = [], favoritePaths: [String] = [], scanDepth: Int = GitNestCore.defaultScanDepth) {
        self.roots = roots
        self.favoritePaths = favoritePaths
        self.scanDepth = scanDepth
    }
}

public enum PathChangeKind: String, Hashable, Codable, Sendable {
    case ordinary
    case renamed
    case copied
    case unmerged
    case untracked
    case ignored
}

public struct FileChange: Hashable, Codable, Sendable, Identifiable {
    public var id: String { path }
    public var path: String
    public var originalPath: String?
    public var kind: PathChangeKind
    /// Index status from porcelain XY, or `.` when unchanged in the index.
    public var stagedCode: String
    /// Work tree status from porcelain XY, or `.` when unchanged in the work tree.
    public var unstagedCode: String

    public init(
        path: String,
        originalPath: String? = nil,
        kind: PathChangeKind,
        stagedCode: String,
        unstagedCode: String
    ) {
        self.path = path
        self.originalPath = originalPath
        self.kind = kind
        self.stagedCode = stagedCode
        self.unstagedCode = unstagedCode
    }

    public var isConflict: Bool { kind == .unmerged }
    public var isUntracked: Bool { kind == .untracked }
    public var isStaged: Bool {
        kind != .untracked && kind != .unmerged && stagedCode != "." && stagedCode != "?"
    }
    public var isUnstaged: Bool {
        kind != .untracked && kind != .unmerged && unstagedCode != "." && unstagedCode != "?"
    }
}

public struct ChangeSummary: Hashable, Codable, Sendable {
    public var uniquePathCount: Int
    public var stagedCount: Int
    public var unstagedCount: Int
    public var untrackedCount: Int
    public var conflictCount: Int

    public init(
        uniquePathCount: Int = 0,
        stagedCount: Int = 0,
        unstagedCount: Int = 0,
        untrackedCount: Int = 0,
        conflictCount: Int = 0
    ) {
        self.uniquePathCount = uniquePathCount
        self.stagedCount = stagedCount
        self.unstagedCount = unstagedCount
        self.untrackedCount = untrackedCount
        self.conflictCount = conflictCount
    }

    public var hasUncommittedChanges: Bool { uniquePathCount > 0 }

    public static func from(changes: [FileChange]) -> ChangeSummary {
        var unique = Set<String>()
        var staged = 0
        var unstaged = 0
        var untracked = 0
        var conflicts = 0
        for change in changes {
            unique.insert(change.path)
            if change.isConflict { conflicts += 1 }
            if change.isUntracked { untracked += 1 }
            if change.isStaged { staged += 1 }
            if change.isUnstaged { unstaged += 1 }
        }
        return ChangeSummary(
            uniquePathCount: unique.count,
            stagedCount: staged,
            unstagedCount: unstaged,
            untrackedCount: untracked,
            conflictCount: conflicts
        )
    }
}

public struct AheadBehind: Hashable, Codable, Sendable {
    public var ahead: Int
    public var behind: Int
    /// Local remote-tracking ref, for example `origin/main`. GitNest never fetches.
    public var comparedTo: String

    public init(ahead: Int, behind: Int, comparedTo: String) {
        self.ahead = ahead
        self.behind = behind
        self.comparedTo = comparedTo
    }
}

public struct LastCommit: Hashable, Codable, Sendable {
    public var oid: String
    public var committedAt: Date
    public var subject: String

    public init(oid: String, committedAt: Date, subject: String) {
        self.oid = oid
        self.committedAt = committedAt
        self.subject = subject
    }
}

public struct RemoteInfo: Hashable, Codable, Sendable {
    public var name: String
    /// Display URL with credentials removed.
    public var displayURL: String
    public var githubHTTPSURL: URL?

    public init(name: String, displayURL: String, githubHTTPSURL: URL?) {
        self.name = name
        self.displayURL = displayURL
        self.githubHTTPSURL = githubHTTPSURL
    }
}

public enum WorkingCopyAvailability: String, Hashable, Codable, Sendable {
    case available
    case missing
    case unreadable
    case gitFailed
}

public struct WorkingCopy: Identifiable, Hashable, Codable, Sendable {
    public var id: String { path }
    public var path: String
    public var name: String
    public var gitDir: String
    public var commonGitDir: String
    public var isLinkedWorktree: Bool
    public var isMainWorktree: Bool
    public var availability: WorkingCopyAvailability
    public var errorMessage: String?
    public var branch: String?
    public var isDetached: Bool
    public var isEmptyRepository: Bool
    public var headOID: String?
    public var upstream: String?
    public var aheadBehind: AheadBehind?
    public var lastCommit: LastCommit?
    public var changes: [FileChange]
    public var summary: ChangeSummary
    public var origin: RemoteInfo?
    public var inspectedAt: Date?

    public init(
        path: String,
        name: String,
        gitDir: String,
        commonGitDir: String,
        isLinkedWorktree: Bool,
        isMainWorktree: Bool,
        availability: WorkingCopyAvailability = .available,
        errorMessage: String? = nil,
        branch: String? = nil,
        isDetached: Bool = false,
        isEmptyRepository: Bool = false,
        headOID: String? = nil,
        upstream: String? = nil,
        aheadBehind: AheadBehind? = nil,
        lastCommit: LastCommit? = nil,
        changes: [FileChange] = [],
        summary: ChangeSummary = ChangeSummary(),
        origin: RemoteInfo? = nil,
        inspectedAt: Date? = nil
    ) {
        self.path = path
        self.name = name
        self.gitDir = gitDir
        self.commonGitDir = commonGitDir
        self.isLinkedWorktree = isLinkedWorktree
        self.isMainWorktree = isMainWorktree
        self.availability = availability
        self.errorMessage = errorMessage
        self.branch = branch
        self.isDetached = isDetached
        self.isEmptyRepository = isEmptyRepository
        self.headOID = headOID
        self.upstream = upstream
        self.aheadBehind = aheadBehind
        self.lastCommit = lastCommit
        self.changes = changes
        self.summary = summary
        self.origin = origin
        self.inspectedAt = inspectedAt
    }

    public var isUncommitted: Bool { summary.hasUncommittedChanges }
    public var isUnpushed: Bool { (aheadBehind?.ahead ?? 0) > 0 }
    public var hasMissingUpstream: Bool { !isDetached && !isEmptyRepository && upstream == nil && availability == .available }
    public var needsAttention: Bool {
        availability != .available
            || summary.conflictCount > 0
            || isUncommitted
            || isUnpushed
            || isDetached
    }

    public var branchLabel: String {
        if isDetached { return "detached" }
        if let branch, !branch.isEmpty { return branch }
        return "—"
    }
}

public struct WorktreeRecord: Hashable, Codable, Sendable, Identifiable {
    public var id: String { path }
    public var path: String
    public var headOID: String?
    public var branch: String?
    public var isDetached: Bool
    public var isBare: Bool
    public var isLocked: Bool
    public var lockReason: String?
    public var isPrunable: Bool
    public var pruneReason: String?
    public var isAvailable: Bool

    public init(
        path: String,
        headOID: String? = nil,
        branch: String? = nil,
        isDetached: Bool = false,
        isBare: Bool = false,
        isLocked: Bool = false,
        lockReason: String? = nil,
        isPrunable: Bool = false,
        pruneReason: String? = nil,
        isAvailable: Bool = true
    ) {
        self.path = path
        self.headOID = headOID
        self.branch = branch
        self.isDetached = isDetached
        self.isBare = isBare
        self.isLocked = isLocked
        self.lockReason = lockReason
        self.isPrunable = isPrunable
        self.pruneReason = pruneReason
        self.isAvailable = isAvailable
    }
}

public struct FileOverlap: Hashable, Codable, Sendable, Identifiable {
    public var id: String { path }
    public var path: String
    public var worktreePaths: [String]

    public init(path: String, worktreePaths: [String]) {
        self.path = path
        self.worktreePaths = worktreePaths
    }
}

public struct RepositoryGroup: Identifiable, Hashable, Codable, Sendable {
    public var id: String { commonGitDir }
    public var commonGitDir: String
    public var displayName: String
    public var workingCopies: [WorkingCopy]
    public var worktrees: [WorktreeRecord]
    public var fileOverlaps: [FileOverlap]

    public init(
        commonGitDir: String,
        displayName: String,
        workingCopies: [WorkingCopy],
        worktrees: [WorktreeRecord] = [],
        fileOverlaps: [FileOverlap] = []
    ) {
        self.commonGitDir = commonGitDir
        self.displayName = displayName
        self.workingCopies = workingCopies
        self.worktrees = worktrees
        self.fileOverlaps = fileOverlaps
    }

    public var primary: WorkingCopy? {
        workingCopies.first(where: \.isMainWorktree) ?? workingCopies.first
    }

    public var hasMultipleWorkingCopies: Bool {
        workingCopies.count > 1 || worktrees.filter { !$0.isBare }.count > 1
    }

    public var needsAttention: Bool {
        workingCopies.contains(where: \.needsAttention) || worktrees.contains { !$0.isAvailable || $0.isPrunable }
    }
}

public struct ScanProgress: Hashable, Sendable {
    public var discoveredRepositories: Int
    public var inspectedWorkingCopies: Int
    public var totalWorkingCopies: Int
    public var currentPath: String?

    public init(
        discoveredRepositories: Int = 0,
        inspectedWorkingCopies: Int = 0,
        totalWorkingCopies: Int = 0,
        currentPath: String? = nil
    ) {
        self.discoveredRepositories = discoveredRepositories
        self.inspectedWorkingCopies = inspectedWorkingCopies
        self.totalWorkingCopies = totalWorkingCopies
        self.currentPath = currentPath
    }
}

public struct ScanSnapshot: Hashable, Sendable {
    public var groups: [RepositoryGroup]
    public var scannedAt: Date
    public var duration: TimeInterval
    public var roots: [ScanRoot]
    public var unavailableRoots: [String]
    public var cancelled: Bool

    public init(
        groups: [RepositoryGroup] = [],
        scannedAt: Date = Date(),
        duration: TimeInterval = 0,
        roots: [ScanRoot] = [],
        unavailableRoots: [String] = [],
        cancelled: Bool = false
    ) {
        self.groups = groups
        self.scannedAt = scannedAt
        self.duration = duration
        self.roots = roots
        self.unavailableRoots = unavailableRoots
        self.cancelled = cancelled
    }

    public var workingCopies: [WorkingCopy] {
        groups.flatMap(\.workingCopies)
    }

    public var attentionCount: Int {
        workingCopies.filter(\.needsAttention).count
    }
}

public enum SidebarFilter: Hashable, Sendable {
    case all
    case needsAttention
    case uncommitted
    case unpushed
    case worktrees
    case favorites
    case fileOverlaps
    case root(UUID)
}

public enum SortColumn: String, Hashable, Codable, Sendable, CaseIterable {
    case name
    case branch
    case changes
    case aheadBehind
    case lastCommit
}

public struct SortOrder: Hashable, Codable, Sendable {
    public var column: SortColumn
    public var ascending: Bool

    public init(column: SortColumn = .name, ascending: Bool = true) {
        self.column = column
        self.ascending = ascending
    }
}

public struct GitVersion: Hashable, Sendable, Comparable {
    public var major: Int
    public var minor: Int
    public var patch: Int

    public init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public static func < (lhs: GitVersion, rhs: GitVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }

    public var supportsWorktreeNUL: Bool { self >= GitVersion(major: 2, minor: 36, patch: 0) }
    public var supportsPathFormatAbsolute: Bool { self >= GitVersion(major: 2, minor: 31, patch: 0) }
    public var supportsPorcelainV2: Bool { self >= GitVersion(major: 2, minor: 11, patch: 0) }
}
