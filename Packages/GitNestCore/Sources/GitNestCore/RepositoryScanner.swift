import Foundation

public struct DiscoveredRepository: Hashable, Sendable {
    public var path: String
    public var gitMarkerIsFile: Bool

    public init(path: String, gitMarkerIsFile: Bool) {
        self.path = path
        self.gitMarkerIsFile = gitMarkerIsFile
    }
}

public struct ScanDiscovery: Hashable, Sendable {
    public var repositories: [DiscoveredRepository]
    public var unavailableRoots: [String]

    public init(repositories: [DiscoveredRepository] = [], unavailableRoots: [String] = []) {
        self.repositories = repositories
        self.unavailableRoots = unavailableRoots
    }
}

public struct RepositoryScanner: Sendable {
    public var maxDepth: Int

    public init(maxDepth: Int = GitNestCore.defaultScanDepth) {
        self.maxDepth = max(1, maxDepth)
    }

    private var fileManager: FileManager { .default }

    public func discover(roots: [ScanRoot], isCancelled: () -> Bool = { false }) -> ScanDiscovery {
        var seen = Set<String>()
        var repositories: [DiscoveredRepository] = []
        var unavailable: [String] = []

        for root in roots {
            if isCancelled() { break }
            let url = root.url.standardizedFileURL
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                unavailable.append(root.path)
                continue
            }
            walk(url, depth: 0, seen: &seen, repositories: &repositories, isCancelled: isCancelled)
        }

        repositories.sort { $0.path < $1.path }
        return ScanDiscovery(repositories: repositories, unavailableRoots: unavailable)
    }

    private func walk(
        _ directory: URL,
        depth: Int,
        seen: inout Set<String>,
        repositories: inout [DiscoveredRepository],
        isCancelled: () -> Bool
    ) {
        if isCancelled() { return }
        if isSymbolicLink(directory) { return }

        if let marker = gitMarker(in: directory) {
            let path = directory.standardizedFileURL.path
            if seen.insert(path).inserted {
                repositories.append(DiscoveredRepository(path: path, gitMarkerIsFile: marker))
            }
        }

        guard depth < maxDepth else { return }

        let children: [URL]
        do {
            children = try fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: []
            )
        } catch {
            return
        }

        for child in children {
            if isCancelled() { return }
            let name = child.lastPathComponent
            if SkipList.shouldSkipDirectory(named: name) { continue }
            if isSymbolicLink(child) { continue }
            guard isDirectory(child) else { continue }
            walk(child, depth: depth + 1, seen: &seen, repositories: &repositories, isCancelled: isCancelled)
        }
    }

    /// Returns whether `.git` is a file (`true`) or a directory (`false`). `nil` if absent.
    public func gitMarker(in directory: URL) -> Bool? {
        let marker = directory.appendingPathComponent(".git")
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: marker.path, isDirectory: &isDirectory) else { return nil }
        if isSymbolicLink(marker) { return nil }
        return !isDirectory.boolValue
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }

    private func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }
}
