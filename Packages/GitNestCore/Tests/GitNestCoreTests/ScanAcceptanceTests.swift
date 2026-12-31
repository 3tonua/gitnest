import Foundation
import Testing
@testable import GitNestCore

@Suite struct ScanAcceptanceTests {
    @Test func scansTemporaryRepositoriesWithoutMutatingThem() async throws {
        let workspace = try IsolatedWorkspace()
        defer { workspace.cleanup() }
        let fixtures = try workspace.makeAcceptanceSet()

        let roots = [
            ScanRoot(path: fixtures.projects.path),
            ScanRoot(path: fixtures.missingRoot.path),
            ScanRoot(path: fixtures.worktree.path),
        ]

        let beforeStatus = try snapshotGitState(fixtures)
        let coordinator = ScanCoordinator(scanner: RepositoryScanner(maxDepth: 5))

        let fullStart = Date()
        let snapshot = await coordinator.scan(roots: roots)
        let fullDuration = Date().timeIntervalSince(fullStart)

        let repeatStart = Date()
        let repeated = await coordinator.scan(roots: roots)
        let repeatDuration = Date().timeIntervalSince(repeatStart)

        print("GitNest full scan: \(String(format: "%.3f", fullDuration))s; repeat scan: \(String(format: "%.3f", repeatDuration))s; copies: \(snapshot.workingCopies.count)")

        #expect(snapshot.unavailableRoots.contains(fixtures.missingRoot.path))
        #expect(repeated.workingCopies.count == snapshot.workingCopies.count)

        let copies = Dictionary(uniqueKeysWithValues: snapshot.workingCopies.map { ($0.path, $0) })
        let alpha = try #require(copies[fixtures.alpha.standardizedFileURL.path] ?? copies[fixtures.alpha.path])
        #expect(alpha.summary.uniquePathCount >= 1)
        #expect(alpha.changes.contains(where: { $0.kind == .renamed || $0.path.contains("renamed") }))
        #expect((alpha.aheadBehind?.ahead ?? 0) >= 1)
        #expect(alpha.aheadBehind?.comparedTo.contains("origin/") == true)

        let worktree = try #require(copies[fixtures.worktree.standardizedFileURL.path] ?? copies[fixtures.worktree.path])
        #expect(worktree.isLinkedWorktree)
        #expect(worktree.summary.uniquePathCount >= 1)

        let lanternGroup = snapshot.groups.first(where: { $0.workingCopies.contains(where: { $0.path.contains("alpha") && !$0.isLinkedWorktree }) })
        #expect(lanternGroup?.hasMultipleWorkingCopies == true)

        let detached = try #require(copies[fixtures.detached.path] ?? copies[fixtures.detached.standardizedFileURL.path])
        #expect(detached.isDetached)

        let noUpstream = try #require(copies[fixtures.noUpstream.path] ?? copies[fixtures.noUpstream.standardizedFileURL.path])
        #expect(noUpstream.hasMissingUpstream)

        let conflict = try #require(copies[fixtures.conflict.path] ?? copies[fixtures.conflict.standardizedFileURL.path])
        #expect(conflict.summary.conflictCount >= 1)

        #expect(copies[fixtures.nestedChild.path] != nil || copies[fixtures.nestedChild.standardizedFileURL.path] != nil)
        #expect(!snapshot.workingCopies.contains(where: { $0.path.contains("node_modules") }))

        let beta = try #require(copies[fixtures.beta.path] ?? copies[fixtures.beta.standardizedFileURL.path])
        #expect((beta.aheadBehind?.behind ?? 0) >= 1 || beta.upstream != nil)

        let afterStatus = try snapshotGitState(fixtures)
        #expect(beforeStatus == afterStatus)
    }

    @Test func unavailablePathDoesNotBlockTheRest() async throws {
        let workspace = try IsolatedWorkspace()
        defer { workspace.cleanup() }
        let repo = workspace.root.appendingPathComponent("solo")
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: repo)
        try FixtureGit.run(["config", "user.name", "Example"], in: repo)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: repo)
        try FixtureGit.write("ok\n", to: repo.appendingPathComponent("ok.txt"))
        try FixtureGit.run(["add", "ok.txt"], in: repo)
        try FixtureGit.run(["commit", "-m", "ok"], in: repo)

        let snapshot = await ScanCoordinator().scan(roots: [
            ScanRoot(path: workspace.root.appendingPathComponent("does-not-exist").path),
            ScanRoot(path: repo.path),
        ])
        #expect(snapshot.unavailableRoots.count == 1)
        #expect(snapshot.workingCopies.contains(where: { $0.name == "solo" && $0.availability == .available }))
    }

    @Test func scannerDoesNotFollowSymlinks() throws {
        let workspace = try IsolatedWorkspace()
        defer { workspace.cleanup() }
        let real = workspace.root.appendingPathComponent("real-repo")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: real)
        let linkParent = workspace.root.appendingPathComponent("links")
        try FileManager.default.createDirectory(at: linkParent, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            at: linkParent.appendingPathComponent("alias"),
            withDestinationURL: real
        )
        let discovery = RepositoryScanner(maxDepth: 4).discover(roots: [ScanRoot(path: linkParent.path)])
        #expect(discovery.repositories.isEmpty)
    }

    private func snapshotGitState(_ fixtures: AcceptanceSet) throws -> [String: String] {
        var state: [String: String] = [:]
        for repo in [fixtures.alpha, fixtures.worktree, fixtures.beta, fixtures.detached, fixtures.noUpstream, fixtures.conflict, fixtures.nestedParent, fixtures.nestedChild] {
            state["status:\(repo.path)"] = try FixtureGit.run(["status", "--porcelain=v2", "--branch"], in: repo)
            state["refs:\(repo.path)"] = try FixtureGit.run(["show-ref"], in: repo)
            let index = repo.appendingPathComponent(".git")
            if FileManager.default.fileExists(atPath: repo.appendingPathComponent(".git/index").path) {
                let data = try Data(contentsOf: repo.appendingPathComponent(".git/index"))
                state["index:\(repo.path)"] = String(data.hashValue)
            } else if let gitFile = try? String(contentsOf: repo.appendingPathComponent(".git"), encoding: .utf8) {
                state["gitfile:\(repo.path)"] = gitFile
                if let gitDirLine = gitFile.split(separator: "\n").first, gitDirLine.hasPrefix("gitdir: ") {
                    let gitDir = String(gitDirLine.dropFirst("gitdir: ".count))
                    let indexURL = URL(fileURLWithPath: gitDir).appendingPathComponent("index")
                    if FileManager.default.fileExists(atPath: indexURL.path) {
                        state["index:\(repo.path)"] = String(try Data(contentsOf: indexURL).hashValue)
                    }
                }
            }
            _ = index
        }
        let files = try FixtureGit.hashTree(fixtures.projects)
        for (path, hash) in files where !path.contains("/.git/") {
            state["file:\(path)"] = hash
        }
        return state
    }
}
