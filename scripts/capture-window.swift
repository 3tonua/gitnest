#!/usr/bin/env swift
// Finds the main on-screen window for a PID and captures only that window.
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 3,
      let pid = Int32(CommandLine.arguments[1])
else {
    fputs("usage: capture-window.swift <pid> <output.png>\n", stderr)
    exit(2)
}

let output = CommandLine.arguments[2]
guard let info = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
    fputs("unable to list windows\n", stderr)
    exit(1)
}

let windows = info.compactMap { item -> (id: UInt32, width: Double, height: Double, name: String)? in
    guard let owner = item[kCGWindowOwnerPID as String] as? Int32, owner == pid else { return nil }
    guard let number = item[kCGWindowNumber as String] as? UInt32 else { return nil }
    let bounds = item[kCGWindowBounds as String] as? [String: Double] ?? [:]
    let width = bounds["Width"] ?? 0
    let height = bounds["Height"] ?? 0
    let name = item[kCGWindowName as String] as? String ?? ""
    let layer = item[kCGWindowLayer as String] as? Int ?? 0
    guard layer == 0, width >= 400, height >= 300 else { return nil }
    return (number, width, height, name)
}

guard let window = windows.max(by: { $0.width * $0.height < $1.width * $1.height }) else {
    fputs("no GitNest window found for pid \(pid)\n", stderr)
    exit(1)
}

try FileManager.default.createDirectory(
    at: URL(fileURLWithPath: output).deletingLastPathComponent(),
    withIntermediateDirectories: true
)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
process.arguments = ["-x", "-o", "-l", String(window.id), output]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0, FileManager.default.fileExists(atPath: output) else {
    fputs("screencapture failed for window \(window.id)\n", stderr)
    exit(1)
}
print("captured \(window.name) \(Int(window.width))x\(Int(window.height)) -> \(output)")
