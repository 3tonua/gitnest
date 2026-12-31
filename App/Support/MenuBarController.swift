import AppKit
import GitNestCore

@MainActor
final class MenuBarController: NSObject {
    private let model: AppModel
    private var item: NSStatusItem?
    private var observation: Any?

    init(model: AppModel) {
        self.model = model
        super.init()
        sync()
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sync() }
        }
    }

    func sync() {
        if model.showMenuBar {
            if item == nil {
                let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                status.button?.image = NSImage(named: "MenuBarIcon")
                status.button?.image?.isTemplate = true
                status.button?.target = self
                status.button?.action = #selector(toggleWindow)
                item = status
            }
            let count = model.attentionCount
            item?.button?.title = count > 0 ? " \(count)" : ""
            item?.button?.toolTip = String(localized: "GitNest: \(count) working copies need attention")
        } else if let item {
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    @objc private func toggleWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.title == "GitNest" || $0.isVisible }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }
}
