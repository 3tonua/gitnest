import AppKit
import Foundation

enum AppRuntime {
    static var isDemo: Bool {
        CommandLine.arguments.contains("--demo")
    }

    /// Overrides GitNest appearance only. Does not change the system appearance.
    static var appearanceOverride: NSAppearance? {
        guard let index = CommandLine.arguments.firstIndex(of: "--appearance"),
              CommandLine.arguments.index(after: index) < CommandLine.arguments.endIndex
        else { return nil }
        switch CommandLine.arguments[CommandLine.arguments.index(after: index)] {
        case "light": return NSAppearance(named: .aqua)
        case "dark": return NSAppearance(named: .darkAqua)
        default: return nil
        }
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
