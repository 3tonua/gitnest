import Foundation

public actor ScanCoordinator {
    public var scanner: RepositoryScanner
    public var inspector: GitInspector
    public var clock: any Clock
    public var maxConcurrent: Int

    public init(
        scanner: RepositoryScanner = RepositoryScanner(),
        inspector: GitInspector = GitInspector(),
        clock: any Clock = SystemClock(),
        maxConcurrent: Int = GitNestCore.defaultMaxConcurrentInspections
    ) {
        self.scanner = scanner
        self.inspector = inspector
        self.clock = clock
        self.maxConcurrent = max(1, maxConcurrent)
    }

    public func scan(
        roots: [ScanRoot],
        previous: ScanSnapshot? = nil,
        refreshOnly paths: Set<String>? = nil,
        progress: (@Sendable (ScanProgress) -> Void)? = nil
    ) async -> ScanSnapshot {
        let started = clock.now
        let discovery = scanner.discover(roots: roots, isCancelled: { Task.isCancelled })
        progress?(ScanProgress(discoveredRepositories: discovery.repositories.count, currentPath: nil))

        let version = await inspector.gitVersion()
        var copiesByPath: [String: WorkingCopy] = [:]
        if let previous, let paths {
            for copy in previous.workingCopies where !paths.contains(copy.path) {
                copiesByPath[copy.path] = copy
            }
        }

        let toInspect: [DiscoveredRepository]
        if let paths {
            toInspect = discovery.repositories.filter { paths.contains($0.path) || copiesByPath[$0.path] == nil }
        } else {
            toInspect = discovery.repositories
        }

        var inspected = 0
        let total = toInspect.count
        let inspector = self.inspector
        await withTaskGroup(of: WorkingCopy.self) { group in
            var iterator = toInspect.makeIterator()
            var inFlight = 0

            func enqueueAvailable() {
                while inFlight < maxConcurrent, let next = iterator.next() {
                    inFlight += 1
                    group.addTask {
                        await inspector.inspect(path: next.path, version: version)
                    }
                }
            }

            enqueueAvailable()
            for await copy in group {
                inFlight -= 1
                copiesByPath[copy.path] = copy
                inspected += 1
                progress?(
                    ScanProgress(
                        discoveredRepositories: discovery.repositories.count,
                        inspectedWorkingCopies: inspected,
                        totalWorkingCopies: total,
                        currentPath: copy.path
                    )
                )
                if Task.isCancelled { group.cancelAll(); break }
                enqueueAvailable()
            }
        }

        var grouped: [String: [WorkingCopy]] = [:]
        for copy in copiesByPath.values {
            grouped[copy.commonGitDir, default: []].append(copy)
        }

        var groups: [RepositoryGroup] = []
        for (common, copies) in grouped {
            let sortedCopies = copies.sorted { lhs, rhs in
                if lhs.isMainWorktree != rhs.isMainWorktree { return lhs.isMainWorktree && !rhs.isMainWorktree }
                return lhs.path < rhs.path
            }
            let probePath = sortedCopies.first(where: { $0.availability == .available })?.path
            var worktrees: [WorktreeRecord] = []
            if let probePath {
                worktrees = await inspector.listWorktrees(at: probePath, version: version)
            }
            let display = sortedCopies.first(where: \.isMainWorktree)?.name
                ?? URL(fileURLWithPath: common).deletingLastPathComponent().lastPathComponent
            groups.append(
                RepositoryGroup(
                    commonGitDir: common,
                    displayName: display,
                    workingCopies: sortedCopies,
                    worktrees: worktrees,
                    fileOverlaps: RepositoryQuery.fileOverlaps(in: sortedCopies)
                )
            )
        }
        groups.sort { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }

        let finished = clock.now
        return ScanSnapshot(
            groups: groups,
            scannedAt: finished,
            duration: finished.timeIntervalSince(started),
            roots: roots,
            unavailableRoots: discovery.unavailableRoots,
            cancelled: Task.isCancelled
        )
    }
}
