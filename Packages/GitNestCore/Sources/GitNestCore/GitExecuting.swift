import Darwin
import Foundation

public struct GitRequest: Hashable, Sendable {
    public var workingDirectory: String?
    public var arguments: [String]
    public var timeout: TimeInterval

    public init(workingDirectory: String? = nil, arguments: [String], timeout: TimeInterval = GitNestCore.defaultGitTimeoutSeconds) {
        self.workingDirectory = workingDirectory
        self.arguments = arguments
        self.timeout = timeout
    }
}

public struct GitCommandResult: Hashable, Sendable {
    public var exitCode: Int32
    public var stdout: Data
    public var stderr: Data
    public var timedOut: Bool

    public init(exitCode: Int32, stdout: Data, stderr: Data, timedOut: Bool = false) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
        self.timedOut = timedOut
    }

    public var stdoutText: String { String(decoding: stdout, as: UTF8.self) }
    public var stderrText: String { String(decoding: stderr, as: UTF8.self) }
    public var succeeded: Bool { exitCode == 0 && !timedOut }
}

public enum GitExecutionError: Error, Hashable, Sendable, LocalizedError {
    case launchFailed(String)
    case timedOut
    case cancelled
    case failed(exitCode: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case .launchFailed(let message): return message
        case .timedOut: return "Git timed out."
        case .cancelled: return "Git was cancelled."
        case .failed(_, let message):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Git failed." : trimmed
        }
    }
}

public protocol GitExecuting: Sendable {
    func run(_ request: GitRequest) async throws -> GitCommandResult
}

/// Invokes system Git with an argument array. Never uses a shell.
public struct GitProcessRunner: GitExecuting {
    public var executable: URL
    public var extraEnvironment: [String: String]

    public init(
        executable: URL = URL(fileURLWithPath: "/usr/bin/git"),
        extraEnvironment: [String: String] = [:]
    ) {
        self.executable = executable
        self.extraEnvironment = extraEnvironment
    }

    public func run(_ request: GitRequest) async throws -> GitCommandResult {
        try Task.checkCancellation()
        return try await withCheckedThrowingContinuation { continuation in
            let box = ResumeBox(continuation)
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try Self.execute(
                        executable: executable,
                        extraEnvironment: extraEnvironment,
                        request: request
                    )
                    box.resume(returning: result)
                } catch {
                    box.resume(throwing: error)
                }
            }
        }
    }

    private static func execute(
        executable: URL,
        extraEnvironment: [String: String],
        request: GitRequest
    ) throws -> GitCommandResult {
        let process = Process()
        process.executableURL = executable
        process.arguments = safePrefix + request.arguments
        if let workingDirectory = request.workingDirectory {
            process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory, isDirectory: true)
        }

        var environment = ProcessInfo.processInfo.environment
        environment["GIT_TERMINAL_PROMPT"] = "0"
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_PAGER"] = "cat"
        environment["GIT_EDITOR"] = "true"
        environment["GIT_SEQUENCE_EDITOR"] = "true"
        environment["GIT_ASKPASS"] = "true"
        environment["SSH_ASKPASS"] = "true"
        environment["GCM_INTERACTIVE"] = "never"
        environment["LC_ALL"] = "C"
        environment["LANG"] = "C"
        environment.removeValue(forKey: "GIT_DIR")
        environment.removeValue(forKey: "GIT_WORK_TREE")
        environment.removeValue(forKey: "GIT_INDEX_FILE")
        for (key, value) in extraEnvironment {
            environment[key] = value
        }
        process.environment = environment

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw GitExecutionError.launchFailed(error.localizedDescription)
        }

        let group = DispatchGroup()
        let outBox = DataBox()
        let errBox = DataBox()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            outBox.data = stdout.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errBox.data = stderr.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        let timeout = max(request.timeout, 0.5)
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }

        if process.isRunning {
            process.terminate()
            let killDeadline = Date().addingTimeInterval(0.4)
            while process.isRunning && Date() < killDeadline {
                Thread.sleep(forTimeInterval: 0.02)
            }
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
            }
            process.waitUntilExit()
            group.wait()
            return GitCommandResult(exitCode: process.terminationStatus, stdout: outBox.data, stderr: errBox.data, timedOut: true)
        }

        process.waitUntilExit()
        group.wait()

        return GitCommandResult(
            exitCode: process.terminationStatus,
            stdout: outBox.data,
            stderr: errBox.data,
            timedOut: false
        )
    }

    /// Shared Git flags that keep inspection read-only and non-interactive.
    public static let safePrefix: [String] = [
        "-c", "core.fsmonitor=false",
        "-c", "core.untrackedCache=false",
        "-c", "core.hooksPath=/var/empty",
        "-c", "diff.external=",
        "-c", "core.pager=cat",
        "-c", "advice.detachedHead=false",
        "-c", "status.renames=true",
        "--no-optional-locks",
    ]
}

private final class DataBox: @unchecked Sendable {
    var data = Data()
}

private final class ResumeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<GitCommandResult, Error>?

    init(_ continuation: CheckedContinuation<GitCommandResult, Error>) {
        self.continuation = continuation
    }

    func resume(returning value: GitCommandResult) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(returning: value)
    }

    func resume(throwing error: Error) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(throwing: error)
    }
}
