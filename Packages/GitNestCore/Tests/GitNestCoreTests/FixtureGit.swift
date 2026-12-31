import Foundation
@testable import GitNestCore

enum FixtureGit {
    @discardableResult
    static func run(_ arguments: [String], in directory: URL, extraEnv: [String: String] = [:]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        var env = ProcessInfo.processInfo.environment
        env["GIT_TERMINAL_PROMPT"] = "0"
        env["GIT_AUTHOR_NAME"] = "Example"
        env["GIT_AUTHOR_EMAIL"] = "dev@example.test"
        env["GIT_COMMITTER_NAME"] = "Example"
        env["GIT_COMMITTER_EMAIL"] = "dev@example.test"
        for (key, value) in extraEnv { env[key] = value }
        process.environment = env
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()
        let out = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let err = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        if process.terminationStatus != 0 {
            throw NSError(domain: "FixtureGit", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: err + out])
        }
        return out
    }

    static func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    static func hashTree(_ root: URL) throws -> [String: String] {
        var hashes: [String: String] = [:]
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [])!
        while let item = enumerator.nextObject() as? URL {
            let values = try item.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { continue }
            let data = try Data(contentsOf: item)
            hashes[item.path] = String(data.hashValue)
        }
        return hashes
    }
}

struct IsolatedWorkspace {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("gitnest-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func cleanup() {
        try? FileManager.default.removeItem(at: root)
    }

    func makeAcceptanceSet() throws -> AcceptanceSet {
        let remote = root.appendingPathComponent("remote.git")
        try FileManager.default.createDirectory(at: remote, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "--bare", "-b", "main"], in: remote)

        let alpha = root.appendingPathComponent("projects/alpha repo")
        try FileManager.default.createDirectory(at: alpha, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: alpha)
        try FixtureGit.run(["config", "user.name", "Example"], in: alpha)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: alpha)
        try FixtureGit.write("hello\n", to: alpha.appendingPathComponent("file with spaces.txt"))
        try FixtureGit.write("unicode\n", to: alpha.appendingPathComponent("файл.txt"))
        try FixtureGit.run(["add", "."], in: alpha)
        try FixtureGit.run(["commit", "-m", "init alpha"], in: alpha)
        try FixtureGit.run(["remote", "add", "origin", remote.path], in: alpha)
        try FixtureGit.run(["push", "-u", "origin", "main"], in: alpha)

        try FixtureGit.write("ahead\n", to: alpha.appendingPathComponent("ahead.txt"))
        try FixtureGit.run(["add", "ahead.txt"], in: alpha)
        try FixtureGit.run(["commit", "-m", "local ahead"], in: alpha)
        try FixtureGit.write("rename-source\n", to: alpha.appendingPathComponent("rename-me.txt"))
        try FixtureGit.run(["add", "rename-me.txt"], in: alpha)
        try FixtureGit.run(["commit", "-m", "add rename source"], in: alpha)
        try FixtureGit.run(["mv", "rename-me.txt", "renamed file.txt"], in: alpha)
        try FixtureGit.write("dirty\n", to: alpha.appendingPathComponent("file with spaces.txt"))

        let beta = root.appendingPathComponent("projects/beta")
        try FixtureGit.run(["clone", remote.path, beta.path], in: root)
        try FixtureGit.run(["config", "user.name", "Example"], in: beta)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: beta)
        try FixtureGit.write("from-beta\n", to: beta.appendingPathComponent("beta.txt"))
        try FixtureGit.run(["add", "beta.txt"], in: beta)
        try FixtureGit.run(["commit", "-m", "beta commit"], in: beta)
        try FixtureGit.run(["push", "origin", "main"], in: beta)
        try FixtureGit.run(["fetch", "origin"], in: alpha)

        let worktree = root.appendingPathComponent("projects/alpha-feature")
        try FixtureGit.run(["worktree", "add", "-b", "feature", worktree.path], in: alpha)
        try FixtureGit.write("feature\n", to: worktree.appendingPathComponent("feature.txt"))

        let detached = root.appendingPathComponent("projects/detached")
        try FileManager.default.createDirectory(at: detached, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: detached)
        try FixtureGit.run(["config", "user.name", "Example"], in: detached)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: detached)
        try FixtureGit.write("d\n", to: detached.appendingPathComponent("d.txt"))
        try FixtureGit.run(["add", "d.txt"], in: detached)
        try FixtureGit.run(["commit", "-m", "detach me"], in: detached)
        try FixtureGit.run(["checkout", "--detach"], in: detached)

        let noUpstream = root.appendingPathComponent("projects/no-upstream")
        try FileManager.default.createDirectory(at: noUpstream, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: noUpstream)
        try FixtureGit.run(["config", "user.name", "Example"], in: noUpstream)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: noUpstream)
        try FixtureGit.write("n\n", to: noUpstream.appendingPathComponent("n.txt"))
        try FixtureGit.run(["add", "n.txt"], in: noUpstream)
        try FixtureGit.run(["commit", "-m", "no upstream"], in: noUpstream)

        let conflict = root.appendingPathComponent("projects/conflict")
        try FixtureGit.run(["clone", remote.path, conflict.path], in: root)
        try FixtureGit.run(["config", "user.name", "Example"], in: conflict)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: conflict)
        try FixtureGit.write("conflict-local\n", to: conflict.appendingPathComponent("shared.txt"))
        try FixtureGit.run(["add", "shared.txt"], in: conflict)
        try FixtureGit.run(["commit", "-m", "local conflict"], in: conflict)

        let other = root.appendingPathComponent("other-clone")
        try FixtureGit.run(["clone", remote.path, other.path], in: root)
        try FixtureGit.run(["config", "user.name", "Example"], in: other)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: other)
        try FixtureGit.write("conflict-remote\n", to: other.appendingPathComponent("shared.txt"))
        try FixtureGit.run(["add", "shared.txt"], in: other)
        try FixtureGit.run(["commit", "-m", "remote conflict"], in: other)
        try FixtureGit.run(["push", "origin", "main"], in: other)
        try FixtureGit.run(["fetch", "origin"], in: conflict)
        try FixtureGit.run(["fetch", "origin"], in: beta)
        _ = try? FixtureGit.run(["merge", "origin/main"], in: conflict)

        let nestedParent = root.appendingPathComponent("projects/nested-parent")
        try FileManager.default.createDirectory(at: nestedParent, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: nestedParent)
        try FixtureGit.run(["config", "user.name", "Example"], in: nestedParent)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: nestedParent)
        try FixtureGit.write("p\n", to: nestedParent.appendingPathComponent("p.txt"))
        try FixtureGit.run(["add", "p.txt"], in: nestedParent)
        try FixtureGit.run(["commit", "-m", "parent"], in: nestedParent)
        let nestedChild = nestedParent.appendingPathComponent("child")
        try FileManager.default.createDirectory(at: nestedChild, withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: nestedChild)
        try FixtureGit.run(["config", "user.name", "Example"], in: nestedChild)
        try FixtureGit.run(["config", "user.email", "dev@example.test"], in: nestedChild)
        try FixtureGit.write("c\n", to: nestedChild.appendingPathComponent("c.txt"))
        try FixtureGit.run(["add", "c.txt"], in: nestedChild)
        try FixtureGit.run(["commit", "-m", "child"], in: nestedChild)

        try FileManager.default.createDirectory(at: root.appendingPathComponent("projects/node_modules/hidden-lib"), withIntermediateDirectories: true)
        try FixtureGit.run(["init", "-b", "main"], in: root.appendingPathComponent("projects/node_modules/hidden-lib"))

        let missing = root.appendingPathComponent("missing-root")

        return AcceptanceSet(
            workspace: root,
            projects: root.appendingPathComponent("projects"),
            alpha: alpha,
            worktree: worktree,
            beta: beta,
            detached: detached,
            noUpstream: noUpstream,
            conflict: conflict,
            nestedParent: nestedParent,
            nestedChild: nestedChild,
            missingRoot: missing
        )
    }
}

struct AcceptanceSet {
    var workspace: URL
    var projects: URL
    var alpha: URL
    var worktree: URL
    var beta: URL
    var detached: URL
    var noUpstream: URL
    var conflict: URL
    var nestedParent: URL
    var nestedChild: URL
    var missingRoot: URL
}
