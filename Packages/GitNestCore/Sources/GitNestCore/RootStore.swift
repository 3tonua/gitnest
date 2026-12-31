import Foundation

public protocol RootStoring: Sendable {
    func load() throws -> StoredRoots
    func save(_ roots: StoredRoots) throws
}

public struct FileRootStore: RootStoring {
    public var fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> StoredRoots {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return StoredRoots()
        }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(StoredRoots.self, from: data)
    }

    public func save(_ roots: StoredRoots) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder.gitNest.encode(roots)
        try data.write(to: fileURL, options: .atomic)
    }
}

public final class MemoryRootStore: RootStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: StoredRoots

    public init(stored: StoredRoots = StoredRoots()) {
        self.stored = stored
    }

    public func load() throws -> StoredRoots {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    public func save(_ roots: StoredRoots) throws {
        lock.lock()
        stored = roots
        lock.unlock()
    }
}

extension JSONEncoder {
    static var gitNest: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
