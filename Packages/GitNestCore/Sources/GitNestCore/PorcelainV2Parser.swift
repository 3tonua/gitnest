import Foundation

public enum PorcelainV2Parser: Sendable {
    public struct Result: Hashable, Sendable {
        public var oid: String?
        public var isInitial: Bool
        public var branch: String?
        public var isDetached: Bool
        public var upstream: String?
        public var aheadBehind: AheadBehind?
        public var changes: [FileChange]

        public init(
            oid: String? = nil,
            isInitial: Bool = false,
            branch: String? = nil,
            isDetached: Bool = false,
            upstream: String? = nil,
            aheadBehind: AheadBehind? = nil,
            changes: [FileChange] = []
        ) {
            self.oid = oid
            self.isInitial = isInitial
            self.branch = branch
            self.isDetached = isDetached
            self.upstream = upstream
            self.aheadBehind = aheadBehind
            self.changes = changes
        }
    }

    public static func parse(_ data: Data) -> Result {
        parseNULSeparated(data)
    }

    public static func parse(_ text: String) -> Result {
        parseNULSeparated(Data(text.utf8))
    }

    private static func parseNULSeparated(_ data: Data) -> Result {
        var result = Result()
        let records = splitRecords(data)
        var index = 0
        while index < records.count {
            let record = records[index]
            index += 1
            if record.isEmpty { continue }
            if record.hasPrefix("# ") {
                applyHeader(String(record.dropFirst(2)), to: &result)
                continue
            }
            guard let kind = record.first else { continue }
            switch kind {
            case "1":
                if let change = parseOrdinary(record) { result.changes.append(change) }
            case "2":
                let original: String
                if index < records.count {
                    original = records[index]
                    index += 1
                } else {
                    original = ""
                }
                if let change = parseRename(record, originalPath: original) {
                    result.changes.append(change)
                }
            case "u":
                if let change = parseUnmerged(record) { result.changes.append(change) }
            case "?":
                let path = pathAfterMarker(record)
                if !path.isEmpty {
                    result.changes.append(
                        FileChange(path: path, kind: .untracked, stagedCode: "?", unstagedCode: "?")
                    )
                }
            case "!":
                continue
            default:
                continue
            }
        }
        if let upstream = result.upstream, result.aheadBehind == nil {
            result.aheadBehind = AheadBehind(ahead: 0, behind: 0, comparedTo: upstream)
        }
        return result
    }

    private static func splitRecords(_ data: Data) -> [String] {
        if data.contains(0) {
            return data.split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        }
        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
    }

    private static func applyHeader(_ header: String, to result: inout Result) {
        if header.hasPrefix("branch.oid ") {
            let value = String(header.dropFirst("branch.oid ".count))
            if value == "(initial)" {
                result.isInitial = true
                result.oid = nil
            } else {
                result.oid = value
            }
        } else if header.hasPrefix("branch.head ") {
            let value = String(header.dropFirst("branch.head ".count))
            if value == "(detached)" {
                result.isDetached = true
                result.branch = nil
            } else {
                result.branch = value
            }
        } else if header.hasPrefix("branch.upstream ") {
            result.upstream = String(header.dropFirst("branch.upstream ".count))
        } else if header.hasPrefix("branch.ab ") {
            let value = String(header.dropFirst("branch.ab ".count))
            let parts = value.split(separator: " ")
            var ahead = 0
            var behind = 0
            for part in parts {
                if part.hasPrefix("+") { ahead = Int(part.dropFirst()) ?? 0 }
                if part.hasPrefix("-") { behind = Int(part.dropFirst()) ?? 0 }
            }
            let comparedTo = result.upstream ?? "local upstream"
            result.aheadBehind = AheadBehind(ahead: ahead, behind: behind, comparedTo: comparedTo)
        }
    }

    private static func parseOrdinary(_ record: String) -> FileChange? {
        // 1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>
        let parts = record.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: false)
        guard parts.count == 9 else { return nil }
        let xy = String(parts[1])
        guard xy.count == 2 else { return nil }
        let path = String(parts[8])
        return FileChange(
            path: path,
            kind: .ordinary,
            stagedCode: String(xy[xy.startIndex]),
            unstagedCode: String(xy[xy.index(after: xy.startIndex)])
        )
    }

    private static func parseRename(_ record: String, originalPath: String) -> FileChange? {
        // 2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <Xscore> <path>
        // original path is the next NUL record when -z is used
        let parts = record.split(separator: " ", maxSplits: 9, omittingEmptySubsequences: false)
        guard parts.count == 10 else { return nil }
        let xy = String(parts[1])
        guard xy.count == 2 else { return nil }
        let score = String(parts[8])
        let path = String(parts[9])
        let kind: PathChangeKind = score.hasPrefix("C") ? .copied : .renamed
        let original = originalPath.isEmpty ? nil : originalPath
        return FileChange(
            path: path,
            originalPath: original,
            kind: kind,
            stagedCode: String(xy[xy.startIndex]),
            unstagedCode: String(xy[xy.index(after: xy.startIndex)])
        )
    }

    private static func parseUnmerged(_ record: String) -> FileChange? {
        // u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>
        let parts = record.split(separator: " ", maxSplits: 10, omittingEmptySubsequences: false)
        guard parts.count == 11 else { return nil }
        let xy = String(parts[1])
        guard xy.count == 2 else { return nil }
        return FileChange(
            path: String(parts[10]),
            kind: .unmerged,
            stagedCode: String(xy[xy.startIndex]),
            unstagedCode: String(xy[xy.index(after: xy.startIndex)])
        )
    }

    private static func pathAfterMarker(_ record: String) -> String {
        guard record.count >= 2 else { return "" }
        let idx = record.index(record.startIndex, offsetBy: 2)
        return String(record[idx...])
    }
}
