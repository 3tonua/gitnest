import Foundation

public enum RemoteURLSanitizer: Sendable {
    public static func displayURL(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return trimmed }

        if let url = URL(string: trimmed), let scheme = url.scheme, scheme != "file" {
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.user = nil
            components?.password = nil
            if let cleaned = components?.string, !cleaned.isEmpty {
                return stripGitSuffix(cleaned)
            }
        }

        if let scp = sanitizeSCP(trimmed) {
            return scp
        }

        return stripCredentialsFallback(trimmed)
    }

    public static func githubHTTPSURL(from raw: String) -> URL? {
        let display = displayURL(from: raw)
        let candidates = [
            display,
            display.replacingOccurrences(of: "git@", with: ""),
        ]
        for candidate in candidates {
            if let parsed = parseGitHub(candidate) {
                return parsed
            }
        }
        return parseGitHub(display)
    }

    private static func parseGitHub(_ value: String) -> URL? {
        var text = value
        if text.hasPrefix("ssh://") {
            text = String(text.dropFirst("ssh://".count))
            if text.hasPrefix("git@") { text = String(text.dropFirst(4)) }
        }
        if text.hasPrefix("git@github.com:") {
            text = "github.com/" + text.dropFirst("git@github.com:".count)
        }
        if text.hasPrefix("github.com:") {
            text = "github.com/" + text.dropFirst("github.com:".count)
        }
        text = text.replacingOccurrences(of: "https://", with: "")
        text = text.replacingOccurrences(of: "http://", with: "")
        text = stripGitSuffix(text)
        let parts = text.split(separator: "/").map(String.init)
        guard parts.count >= 3, parts[0].lowercased() == "github.com" else { return nil }
        let owner = parts[1]
        let repo = parts[2]
        guard !owner.isEmpty, !repo.isEmpty else { return nil }
        return URL(string: "https://github.com/\(owner)/\(repo)")
    }

    private static func sanitizeSCP(_ value: String) -> String? {
        // git@host:owner/repo.git
        guard let at = value.firstIndex(of: "@"), let colon = value[at...].firstIndex(of: ":") else {
            if let colon = value.firstIndex(of: ":"), !value.contains("://") {
                let host = String(value[..<colon])
                let path = String(value[value.index(after: colon)...])
                return stripGitSuffix("\(host)/\(path)")
            }
            return nil
        }
        let host = String(value[value.index(after: at)..<colon])
        let path = String(value[value.index(after: colon)...])
        return stripGitSuffix("\(host)/\(path)")
    }

    private static func stripCredentialsFallback(_ value: String) -> String {
        guard let schemeRange = value.range(of: "://") else { return stripGitSuffix(value) }
        let afterScheme = value[schemeRange.upperBound...]
        if let at = afterScheme.firstIndex(of: "@") {
            let rest = afterScheme[afterScheme.index(after: at)...]
            return stripGitSuffix(String(value[..<schemeRange.upperBound]) + rest)
        }
        return stripGitSuffix(value)
    }

    private static func stripGitSuffix(_ value: String) -> String {
        if value.hasSuffix(".git") { return String(value.dropLast(4)) }
        return value
    }
}
