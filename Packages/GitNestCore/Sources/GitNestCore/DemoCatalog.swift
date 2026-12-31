import Foundation

/// Fictional repositories used by `--demo`. Paths never point at the user's folders.
public enum DemoCatalog: Sendable {
    public static let roots: [ScanRoot] = [
        ScanRoot(id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-000000000001")!, path: "/Demo/Harbor"),
        ScanRoot(id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-000000000002")!, path: "/Demo/Studio"),
    ]

    public static func snapshot(now: Date = Date()) -> ScanSnapshot {
        let harborMain = WorkingCopy(
            path: "/Demo/Harbor/atlas-notes",
            name: "atlas-notes",
            gitDir: "/Demo/Harbor/atlas-notes/.git",
            commonGitDir: "/Demo/Harbor/atlas-notes/.git",
            isLinkedWorktree: false,
            isMainWorktree: true,
            branch: "main",
            upstream: "origin/main",
            aheadBehind: AheadBehind(ahead: 2, behind: 0, comparedTo: "origin/main"),
            lastCommit: LastCommit(oid: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", committedAt: now.addingTimeInterval(-3600), subject: "Draft the harbor index"),
            changes: [
                FileChange(path: "README.md", kind: .ordinary, stagedCode: "M", unstagedCode: "."),
                FileChange(path: "notes/todo.md", kind: .ordinary, stagedCode: ".", unstagedCode: "M"),
            ],
            summary: ChangeSummary(uniquePathCount: 2, stagedCount: 1, unstagedCount: 1, untrackedCount: 0, conflictCount: 0),
            origin: RemoteInfo(name: "origin", displayURL: "https://github.com/example/atlas-notes", githubHTTPSURL: URL(string: "https://github.com/example/atlas-notes")),
            inspectedAt: now
        )

        let lanternMain = WorkingCopy(
            path: "/Demo/Harbor/lantern",
            name: "lantern",
            gitDir: "/Demo/Harbor/lantern/.git",
            commonGitDir: "/Demo/Harbor/lantern/.git",
            isLinkedWorktree: false,
            isMainWorktree: true,
            branch: "main",
            lastCommit: LastCommit(oid: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", committedAt: now.addingTimeInterval(-86_400), subject: "Initial lantern sketch"),
            origin: RemoteInfo(name: "origin", displayURL: "https://github.com/example/lantern", githubHTTPSURL: URL(string: "https://github.com/example/lantern")),
            inspectedAt: now
        )
        let lanternFeature = WorkingCopy(
            path: "/Demo/Harbor/lantern-worktrees/feature-glow",
            name: "feature-glow",
            gitDir: "/Demo/Harbor/lantern/.git/worktrees/feature-glow",
            commonGitDir: "/Demo/Harbor/lantern/.git",
            isLinkedWorktree: true,
            isMainWorktree: false,
            branch: "feature/glow",
            lastCommit: LastCommit(oid: "cccccccccccccccccccccccccccccccccccccccc", committedAt: now.addingTimeInterval(-7200), subject: "Try a brighter glow"),
            changes: [
                FileChange(path: "Sources/Glow.swift", kind: .ordinary, stagedCode: ".", unstagedCode: "M"),
                FileChange(path: "README.md", kind: .untracked, stagedCode: "?", unstagedCode: "?"),
            ],
            summary: ChangeSummary(uniquePathCount: 2, stagedCount: 0, unstagedCount: 1, untrackedCount: 1, conflictCount: 0),
            inspectedAt: now
        )

        let conflicted = WorkingCopy(
            path: "/Demo/Studio/pixel-kit",
            name: "pixel-kit",
            gitDir: "/Demo/Studio/pixel-kit/.git",
            commonGitDir: "/Demo/Studio/pixel-kit/.git",
            isLinkedWorktree: false,
            isMainWorktree: true,
            branch: "main",
            upstream: "origin/main",
            aheadBehind: AheadBehind(ahead: 1, behind: 1, comparedTo: "origin/main"),
            lastCommit: LastCommit(oid: "dddddddddddddddddddddddddddddddddddddddd", committedAt: now.addingTimeInterval(-10_800), subject: "Merge palette tokens"),
            changes: [
                FileChange(path: "palette.json", kind: .unmerged, stagedCode: "U", unstagedCode: "U"),
            ],
            summary: ChangeSummary(uniquePathCount: 1, stagedCount: 0, unstagedCount: 0, untrackedCount: 0, conflictCount: 1),
            origin: RemoteInfo(name: "origin", displayURL: "https://github.com/example/pixel-kit", githubHTTPSURL: URL(string: "https://github.com/example/pixel-kit")),
            inspectedAt: now
        )

        let detached = WorkingCopy(
            path: "/Demo/Studio/archive/old-tool",
            name: "old-tool",
            gitDir: "/Demo/Studio/archive/old-tool/.git",
            commonGitDir: "/Demo/Studio/archive/old-tool/.git",
            isLinkedWorktree: false,
            isMainWorktree: true,
            isDetached: true,
            headOID: "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee",
            lastCommit: LastCommit(oid: "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee", committedAt: now.addingTimeInterval(-604_800), subject: "Freeze the old tool"),
            inspectedAt: now
        )

        let missing = WorkingCopy(
            path: "/Demo/Studio/missing-copy",
            name: "missing-copy",
            gitDir: "",
            commonGitDir: "/Demo/Studio/missing-copy/.git",
            isLinkedWorktree: true,
            isMainWorktree: false,
            availability: .missing,
            errorMessage: "The working copy path is unavailable."
        )

        let groups = [
            RepositoryGroup(
                commonGitDir: harborMain.commonGitDir,
                displayName: "atlas-notes",
                workingCopies: [harborMain],
                worktrees: [WorktreeRecord(path: harborMain.path, headOID: harborMain.headOID, branch: "main")]
            ),
            RepositoryGroup(
                commonGitDir: lanternMain.commonGitDir,
                displayName: "lantern",
                workingCopies: [lanternMain, lanternFeature],
                worktrees: [
                    WorktreeRecord(path: lanternMain.path, branch: "main"),
                    WorktreeRecord(path: lanternFeature.path, branch: "feature/glow"),
                ],
                fileOverlaps: []
            ),
            RepositoryGroup(
                commonGitDir: conflicted.commonGitDir,
                displayName: "pixel-kit",
                workingCopies: [conflicted],
                worktrees: [WorktreeRecord(path: conflicted.path, branch: "main")]
            ),
            RepositoryGroup(
                commonGitDir: detached.commonGitDir,
                displayName: "old-tool",
                workingCopies: [detached],
                worktrees: [WorktreeRecord(path: detached.path, isDetached: true)]
            ),
            RepositoryGroup(
                commonGitDir: missing.commonGitDir,
                displayName: "missing-copy",
                workingCopies: [missing],
                worktrees: [WorktreeRecord(path: missing.path, isPrunable: true, isAvailable: false)]
            ),
        ]

        return ScanSnapshot(groups: groups, scannedAt: now, duration: 0.04, roots: roots)
    }
}
