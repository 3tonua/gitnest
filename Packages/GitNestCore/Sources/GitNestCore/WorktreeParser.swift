import Foundation

public enum WorktreeParser: Sendable {
    public static func parse(_ data: Data, fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [WorktreeRecord] {
        if data.contains(0) {
            return parseNUL(data, fileExists: fileExists)
        }
        return parseLines(String(decoding: data, as: UTF8.self), fileExists: fileExists)
    }

    public static func parse(_ text: String, fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [WorktreeRecord] {
        parse(Data(text.utf8), fileExists: fileExists)
    }

    private static func parseNUL(_ data: Data, fileExists: (String) -> Bool) -> [WorktreeRecord] {
        let tokens = data.split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        var records: [WorktreeRecord] = []
        var current: WorktreeRecord?
        for token in tokens {
            if token.isEmpty {
                if let current { records.append(finalize(current, fileExists: fileExists)) }
                current = nil
                continue
            }
            apply(token, to: &current)
        }
        if let current { records.append(finalize(current, fileExists: fileExists)) }
        return records
    }

    private static func parseLines(_ text: String, fileExists: (String) -> Bool) -> [WorktreeRecord] {
        var records: [WorktreeRecord] = []
        var current: WorktreeRecord?
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(raw)
            if line.isEmpty {
                if let current { records.append(finalize(current, fileExists: fileExists)) }
                current = nil
                continue
            }
            apply(line, to: &current)
        }
        if let current { records.append(finalize(current, fileExists: fileExists)) }
        return records
    }

    private static func apply(_ line: String, to current: inout WorktreeRecord?) {
        if line.hasPrefix("worktree ") {
            current = WorktreeRecord(path: String(line.dropFirst("worktree ".count)))
            return
        }
        guard var record = current else { return }
        if line.hasPrefix("HEAD ") {
            record.headOID = String(line.dropFirst("HEAD ".count))
        } else if line.hasPrefix("branch ") {
            let ref = String(line.dropFirst("branch ".count))
            record.branch = ref.hasPrefix("refs/heads/") ? String(ref.dropFirst("refs/heads/".count)) : ref
        } else if line == "detached" {
            record.isDetached = true
        } else if line == "bare" {
            record.isBare = true
        } else if line == "locked" {
            record.isLocked = true
        } else if line.hasPrefix("locked ") {
            record.isLocked = true
            record.lockReason = String(line.dropFirst("locked ".count))
        } else if line == "prunable" {
            record.isPrunable = true
        } else if line.hasPrefix("prunable ") {
            record.isPrunable = true
            record.pruneReason = String(line.dropFirst("prunable ".count))
        }
        current = record
    }

    private static func finalize(_ record: WorktreeRecord, fileExists: (String) -> Bool) -> WorktreeRecord {
        var copy = record
        copy.isAvailable = fileExists(record.path)
        return copy
    }
}
