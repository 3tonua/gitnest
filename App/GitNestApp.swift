import AppKit
import SwiftUI

@main
struct GitNestApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.bootstrap()

    var body: some Scene {
        WindowGroup("GitNest") {
            ContentView(model: model)
                .frame(minWidth: 860, minHeight: 520)
                .onAppear { appDelegate.attach(model: model) }
        }
        .defaultSize(width: 1000, height: 650)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appInfo) {
                AboutCommands()
            }
            CommandMenu(String(localized: "Scan")) {
                Button(String(localized: "Refresh")) { model.refresh() }
                    .keyboardShortcut("r", modifiers: .command)
                Button(String(localized: "Add Folder…")) { model.addRoot() }
                    .keyboardShortcut("o", modifiers: .command)
                    .disabled(model.isDemo)
                Button(String(localized: "Cancel Scan")) { model.cancelScan() }
                    .disabled(!model.isScanning)
            }
        }

        Settings {
            SettingsView(model: model)
        }

        Window(String(localized: "About GitNest"), id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
    }
}

private struct AboutCommands: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(String(localized: "About GitNest")) {
            openWindow(id: "about")
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var menuBar: MenuBarController?

    func attach(model: AppModel) {
        self.model = model
        if menuBar == nil {
            menuBar = MenuBarController(model: model)
        }
        menuBar?.sync()
        if !model.isDemo, model.snapshot.groups.isEmpty, !model.roots.isEmpty {
            model.refresh()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let appearance = AppRuntime.appearanceOverride {
            NSApp.appearance = appearance
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            sender.activate(ignoringOtherApps: true)
            sender.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}
