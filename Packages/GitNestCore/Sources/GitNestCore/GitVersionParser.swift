import Foundation

public enum GitVersionParser: Sendable {
    public static func parse(_ text: String) -> GitVersion? {
        // git version 2.54.0 (Apple Git-157)
        let scanner = text.split(whereSeparator: { $0.isWhitespace })
        guard let index = scanner.firstIndex(of: "version"), scanner.index(after: index) < scanner.endIndex else {
            return nil
        }
        let raw = scanner[scanner.index(after: index)]
        let numeric = raw.split(separator: ".").prefix(3).compactMap { part -> Int? in
            let digits = part.prefix(while: \.isNumber)
            return Int(digits)
        }
        guard numeric.count >= 2 else { return nil }
        return GitVersion(major: numeric[0], minor: numeric[1], patch: numeric.count > 2 ? numeric[2] : 0)
    }
}
