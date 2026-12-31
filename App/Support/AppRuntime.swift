import Foundation

enum AppRuntime {
    static var isDemo: Bool {
        CommandLine.arguments.contains("--demo")
    }

    static var githubURL: URL {
        URL(string: "https://github.com/3tonua/gitnest")!
    }

    static var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    static func supportDirectory(demo: Bool) -> URL {
        if demo {
            return FileManager.default.temporaryDirectory.appendingPathComponent("GitNestDemo-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("GitNest", isDirectory: true)
    }
}
