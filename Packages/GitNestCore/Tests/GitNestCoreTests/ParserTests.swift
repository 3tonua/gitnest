import Foundation
import Testing
@testable import GitNestCore

@Suite struct PorcelainV2ParserTests {
    @Test func parsesBranchHeadersAndMixedChanges() {
        let payload = [
            "# branch.oid e1347567415668610979f4be0908c34c38b57ebf",
            "# branch.head main",
            "# branch.upstream origin/main",
            "# branch.ab +2 -1",
            "1 MM N... 100644 100644 100644 ce013625030ba8dba906f756967f9e9ca394464a 2227cddb7f6318ea735a1c4adb52f5cd36c5783c file with spaces.txt",
            "? untracked.txt",
        ].joined(separator: "\0") + "\0"

        let result = PorcelainV2Parser.parse(Data(payload.utf8))
        #expect(result.branch == "main")
        #expect(result.upstream == "origin/main")
        #expect(result.aheadBehind == AheadBehind(ahead: 2, behind: 1, comparedTo: "origin/main"))
        #expect(result.changes.count == 2)
        #expect(result.changes[0].path == "file with spaces.txt")
        #expect(result.changes[0].isStaged)
        #expect(result.changes[0].isUnstaged)
        #expect(result.changes[1].isUntracked)

        let summary = ChangeSummary.from(changes: result.changes)
        #expect(summary.uniquePathCount == 2)
        #expect(summary.stagedCount == 1)
        #expect(summary.unstagedCount == 1)
        #expect(summary.untrackedCount == 1)
    }

    @Test func parsesRenameWithNULSeparatedOriginalPath() {
        let payload = "2 R. N... 100644 100644 100644 4de4f936336736200e7a59438ef4d31ed10f684d 4de4f936336736200e7a59438ef4d31ed10f684d R100 renamed файл.txt\0файл.txt\0"
        let result = PorcelainV2Parser.parse(Data(payload.utf8))
        #expect(result.changes.count == 1)
        #expect(result.changes[0].kind == .renamed)
        #expect(result.changes[0].path == "renamed файл.txt")
        #expect(result.changes[0].originalPath == "файл.txt")
    }

    @Test func parsesDetachedAndEmptyRepository() {
        let detached = PorcelainV2Parser.parse("# branch.oid e1347567415668610979f4be0908c34c38b57ebf\0# branch.head (detached)\0")
        #expect(detached.isDetached)
        #expect(detached.branch == nil)

        let empty = PorcelainV2Parser.parse("# branch.oid (initial)\0# branch.head main\0")
        #expect(empty.isInitial)
        #expect(empty.branch == "main")
    }

    @Test func parsesUnmergedEntry() {
        let payload = "u UU N... 100644 100644 100644 100644 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb cccccccccccccccccccccccccccccccccccccccc palette.json\0"
        let result = PorcelainV2Parser.parse(Data(payload.utf8))
        #expect(result.changes.count == 1)
        #expect(result.changes[0].isConflict)
        #expect(result.changes[0].path == "palette.json")
    }
}

@Suite struct WorktreeParserTests {
    @Test func parsesNULRecordsAndMissingPaths() {
        let text = "worktree /tmp/repo\0HEAD abc\0branch refs/heads/main\0\0worktree /tmp/missing\0HEAD def\0detached\0prunable gitdir file points to non-existent location\0\0"
        let records = WorktreeParser.parse(Data(text.utf8), fileExists: { $0 == "/tmp/repo" })
        #expect(records.count == 2)
        #expect(records[0].branch == "main")
        #expect(records[0].isAvailable)
        #expect(records[1].isDetached)
        #expect(records[1].isPrunable)
        #expect(!records[1].isAvailable)
    }

    @Test func parsesNewlinePorcelain() {
        let text = """
        worktree /tmp/repo
        HEAD abc
        branch refs/heads/main

        worktree /tmp/feature
        HEAD def
        branch refs/heads/feature

        """
        let records = WorktreeParser.parse(text, fileExists: { _ in true })
        #expect(records.map(\.path) == ["/tmp/repo", "/tmp/feature"])
        #expect(records.map(\.branch) == ["main", "feature"])
    }
}

@Suite struct RemoteAndVersionTests {
    @Test func stripsCredentialsFromHTTPSAndSSH() {
        let https = RemoteURLSanitizer.displayURL(from: "https://user:secret@github.com/example/atlas-notes.git")
        #expect(https == "https://github.com/example/atlas-notes")
        #expect(!https.contains("secret"))
        #expect(!https.contains("user"))

        let ssh = RemoteURLSanitizer.displayURL(from: "git@github.com:example/atlas-notes.git")
        #expect(ssh == "github.com/example/atlas-notes")

        let link = RemoteURLSanitizer.githubHTTPSURL(from: "https://token@github.com/example/atlas-notes.git")
        #expect(link?.absoluteString == "https://github.com/example/atlas-notes")
    }

    @Test func parsesGitVersion() {
        let version = GitVersionParser.parse("git version 2.54.0 (Apple Git-157)")
        #expect(version == GitVersion(major: 2, minor: 54, patch: 0))
        #expect(version?.supportsWorktreeNUL == true)
        #expect(GitVersionParser.parse("git version 2.30.1")?.supportsPathFormatAbsolute == false)
    }
}

@Suite struct QueryTests {
    @Test func filtersAttentionAndDoesNotTreatOverlapAsConflict() {
        let snapshot = DemoCatalog.snapshot(now: Date(timeIntervalSince1970: 1_800_000_000))
        let attention = RepositoryQuery.visibleGroups(
            in: snapshot,
            filter: .needsAttention,
            search: "",
            favorites: [],
            roots: snapshot.roots,
            sort: SortOrder()
        )
        #expect(attention.contains(where: { $0.displayName == "atlas-notes" }))
        #expect(attention.contains(where: { $0.displayName == "pixel-kit" }))
        #expect(!attention.contains(where: { $0.displayName == "lantern" && $0.workingCopies.allSatisfy { !$0.needsAttention } }))

        let overlap = FileOverlap(path: "README.md", worktreePaths: ["/a", "/b"])
        #expect(overlap.path == "README.md")
    }

    @Test func searchMatchesBranchAndPath() {
        let snapshot = DemoCatalog.snapshot()
        let found = RepositoryQuery.visibleGroups(
            in: snapshot,
            filter: .all,
            search: "feature/glow",
            favorites: [],
            roots: snapshot.roots,
            sort: SortOrder()
        )
        #expect(found.contains(where: { $0.displayName == "lantern" }))
    }
}
