import Foundation

public struct GitInspector: Sendable {
    public var git: any GitExecuting
    public var clock: any Clock
    public var timeout: TimeInterval

    public init(
        git: any GitExecuting = GitProcessRunner(),
        clock: any Clock = SystemClock(),
        timeout: TimeInterval = GitNestCore.defaultGitTimeoutSeconds
    ) {
        self.git = git
        self.clock = clock
        self.timeout = timeout
    }

    public func gitVersion() async -> GitVersion? {
        guard let result = try? await git.run(GitRequest(arguments: ["--version"], timeout: timeout)),
              result.succeeded
        else { return nil }
        return GitVersionParser.parse(result.stdoutText)
    }

    public func inspect(path: String, version: GitVersion?) async -> WorkingCopy {
        let name = URL(fileURLWithPath: path).lastPathComponent
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        if !exists || !isDirectory.boolValue {
            return WorkingCopy(
                path: path,
                name: name,
                gitDir: "",
                commonGitDir: path,
                isLinkedWorktree: false,
                isMainWorktree: true,
                availability: .missing,
                errorMessage: "The working copy path is unavailable."
            )
        }

        do {
            let identity = try await resolveIdentity(path: path, version: version)
            let status = try await readStatus(path: path)
            let lastCommit = await readLastCommit(path: path, empty: status.isInitial)
            let origin = await readOrigin(path: path)
            let summary = ChangeSummary.from(changes: status.changes)
            let gitDir = identity.gitDir
            let common = identity.commonGitDir
            let linked = gitDir != common
            return WorkingCopy(
                path: path,
                name: name,
                gitDir: gitDir,
                commonGitDir: common,
                isLinkedWorktree: linked,
                isMainWorktree: !linked,
                availability: .available,
                branch: status.branch,
                isDetached: status.isDetached,
                isEmptyRepository: status.isInitial,
                headOID: status.oid,
                upstream: status.upstream,
                aheadBehind: status.aheadBehind,
                lastCommit: lastCommit,
                changes: status.changes,
                summary: summary,
                origin: origin,
                inspectedAt: clock.now
            )
        } catch is CancellationError {
            return WorkingCopy(
                path: path,
                name: name,
                gitDir: "",
                commonGitDir: path,
                isLinkedWorktree: false,
                isMainWorktree: true,
                availability: .gitFailed,
                errorMessage: "Inspection cancelled."
            )
        } catch {
            return WorkingCopy(
                path: path,
                name: name,
                gitDir: "",
                commonGitDir: path,
                isLinkedWorktree: false,
                isMainWorktree: true,
                availability: .gitFailed,
                errorMessage: error.localizedDescription
            )
        }
    }

    public func listWorktrees(at path: String, version: GitVersion?) async -> [WorktreeRecord] {
        var arguments = ["worktree", "list", "--porcelain"]
        if version?.supportsWorktreeNUL ?? true {
            arguments.append("-z")
        }
        guard let result = try? await git.run(
            GitRequest(workingDirectory: path, arguments: arguments, timeout: timeout)
        ), result.succeeded else {
            return []
        }
        return WorktreeParser.parse(result.stdout)
    }

    private struct Identity {
        var gitDir: String
        var commonGitDir: String
    }

    private func resolveIdentity(path: String, version: GitVersion?) async throws -> Identity {
        var arguments = ["rev-parse"]
        if version?.supportsPathFormatAbsolute ?? true {
            arguments += ["--path-format=absolute"]
        }
        arguments += ["--git-dir", "--git-common-dir", "--is-bare-repository"]
        let result = try await git.run(GitRequest(workingDirectory: path, arguments: arguments, timeout: timeout))
        if result.timedOut { throw GitExecutionError.timedOut }
        guard result.succeeded else {
            throw GitExecutionError.failed(exitCode: result.exitCode, message: result.stderrText)
        }
        let lines = result.stdoutText.split(whereSeparator: \.isNewline).map(String.init)
        guard lines.count >= 3 else {
            throw GitExecutionError.failed(exitCode: result.exitCode, message: "Unexpected rev-parse output.")
        }
        if lines[2] == "true" {
            throw GitExecutionError.failed(exitCode: 1, message: "Bare repositories are not shown in GitNest 0.1.0.")
        }
        let gitDir = absolutize(lines[0], relativeTo: path)
        let common = absolutize(lines[1], relativeTo: path)
        return Identity(gitDir: gitDir, commonGitDir: common)
    }

    private func readStatus(path: String) async throws -> PorcelainV2Parser.Result {
        let result = try await git.run(
            GitRequest(
                workingDirectory: path,
                arguments: ["status", "--porcelain=v2", "--branch", "-z", "--untracked-files=normal"],
                timeout: timeout
            )
        )
        if result.timedOut { throw GitExecutionError.timedOut }
        guard result.succeeded else {
            throw GitExecutionError.failed(exitCode: result.exitCode, message: result.stderrText)
        }
        return PorcelainV2Parser.parse(result.stdout)
    }

    private func readLastCommit(path: String, empty: Bool) async -> LastCommit? {
        if empty { return nil }
        guard let result = try? await git.run(
            GitRequest(
                workingDirectory: path,
                arguments: ["log", "-1", "--format=%H%x00%ct%x00%s"],
                timeout: timeout
            )
        ), result.succeeded else { return nil }
        let parts = result.stdout.split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        guard parts.count >= 3, let timestamp = TimeInterval(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        let subject = parts[2].trimmingCharacters(in: .newlines)
        return LastCommit(oid: parts[0], committedAt: Date(timeIntervalSince1970: timestamp), subject: subject)
    }

    private func readOrigin(path: String) async -> RemoteInfo? {
        guard let result = try? await git.run(
            GitRequest(workingDirectory: path, arguments: ["remote", "get-url", "origin"], timeout: timeout)
        ), result.succeeded else { return nil }
        let raw = result.stdoutText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        return RemoteInfo(
            name: "origin",
            displayURL: RemoteURLSanitizer.displayURL(from: raw),
            githubHTTPSURL: RemoteURLSanitizer.githubHTTPSURL(from: raw)
        )
    }

    private func absolutize(_ value: String, relativeTo workingDirectory: String) -> String {
        if value.hasPrefix("/") {
            return URL(fileURLWithPath: value).standardizedFileURL.path
        }
        return URL(fileURLWithPath: workingDirectory).appendingPathComponent(value).standardizedFileURL.path
    }
}
