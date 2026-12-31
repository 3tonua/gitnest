import Foundation

public enum SkipList: Sendable {
    public static let directoryNames: Set<String> = [
        ".git",
        "node_modules",
        ".build",
        "DerivedData",
        "Pods",
        "Carthage",
        ".swiftpm",
        "vendor",
        "dist",
        ".Trash",
        "xcuserdata",
        ".gradle",
        "target",
        ".idea",
        ".venv",
        "venv",
        "__pycache__",
        ".tox",
        "coverage",
        ".next",
        ".nuxt",
        "bower_components",
        ".yarn",
        ".pnpm-store",
        "Pods",
        ".hg",
        ".svn",
    ]

    public static func shouldSkipDirectory(named name: String) -> Bool {
        directoryNames.contains(name)
    }
}
