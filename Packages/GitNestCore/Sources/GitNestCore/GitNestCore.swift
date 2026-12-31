/// GitNestCore owns typed models, scanning, Git parsing and queries.
/// It stays free of AppKit and SwiftUI so the same logic can run in tests.
public enum GitNestCore: Sendable {
    public static let version = "0.1.0"
    public static let defaultScanDepth = 6
    public static let defaultGitTimeoutSeconds: Double = 12
    public static let defaultMaxConcurrentInspections = 4
}
