import AppKit
import Foundation
import GitNestCore
import Observation
import UniformTypeIdentifiers

@MainActor
@Observable
final class AppModel {
    var roots: [ScanRoot] = []
    var favorites: Set<String> = []
    var snapshot = ScanSnapshot()
    var filter: SidebarFilter = .all
    var search = ""
    var sort = SortOrder()
    var selectedCopyID: String?
    var isScanning = false
    var progress = ScanProgress()
    var lastError: String?
    var scanDepth = GitNestCore.defaultScanDepth
    var showMenuBar = true
    var editorAppPath = ""
    let isDemo: Bool

    private let store: any RootStoring
    private var scanTask: Task<Void, Never>?
    private var accessedURLs: [URL] = []
    private var refreshWork: DispatchWorkItem?
    private let defaults: UserDefaults
    private var watcher: FolderWatcher?

    var visibleGroups: [RepositoryGroup] {
        RepositoryQuery.visibleGroups(
            in: snapshot,
            filter: filter,
            search: search,
            favorites: favorites,
            roots: roots,
            sort: sort
        )
    }

    var selectedCopy: WorkingCopy? {
        snapshot.workingCopies.first(where: { $0.id == selectedCopyID })
    }

    var selectedGroup: RepositoryGroup? {
        guard let selectedCopy else { return nil }
        return snapshot.groups.first(where: { $0.commonGitDir == selectedCopy.commonGitDir })
    }

    var attentionCount: Int { snapshot.attentionCount }

    static func bootstrap() -> AppModel {
        AppModel(isDemo: AppRuntime.isDemo)
    }

    init(isDemo: Bool) {
        self.isDemo = isDemo
        if isDemo {
            let suite = "gitnest.demo.\(ProcessInfo.processInfo.processIdentifier)"
            defaults = UserDefaults(suiteName: suite) ?? .standard
            store = MemoryRootStore(stored: StoredRoots(roots: DemoCatalog.roots, favoritePaths: ["/Demo/Harbor/atlas-notes"]))
        } else {
            defaults = .standard
            let directory = AppRuntime.supportDirectory(demo: false)
            store = FileRootStore(fileURL: directory.appendingPathComponent("roots.json"))
        }
        showMenuBar = defaults.object(forKey: "showMenuBar") as? Bool ?? true
        editorAppPath = defaults.string(forKey: "editorAppPath") ?? ""
        scanDepth = defaults.object(forKey: "scanDepth") as? Int ?? GitNestCore.defaultScanDepth
        loadPersistedRoots()
        if !isDemo {
            watcher = FolderWatcher { [weak self] in
                Task { @MainActor in self?.scheduleRefresh() }
            }
            watcher?.watch(paths: roots.map(\.path))
        }
        if isDemo {
            snapshot = DemoCatalog.snapshot()
            roots = DemoCatalog.roots
            favorites = ["/Demo/Harbor/atlas-notes"]
            selectedCopyID = snapshot.workingCopies.first?.id
        }
    }

    func loadPersistedRoots() {
        guard !isDemo else { return }
        do {
            let stored = try store.load()
            roots = stored.roots
            favorites = Set(stored.favoritePaths)
            scanDepth = stored.scanDepth
            restoreAccess()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func persist() {
        guard !isDemo else { return }
        do {
            try store.save(StoredRoots(roots: roots, favoritePaths: Array(favorites).sorted(), scanDepth: scanDepth))
        } catch {
            lastError = error.localizedDescription
        }
        defaults.set(showMenuBar, forKey: "showMenuBar")
        defaults.set(editorAppPath, forKey: "editorAppPath")
        defaults.set(scanDepth, forKey: "scanDepth")
    }

    func addRoot() {
        guard !isDemo else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Choose")
        panel.message = String(localized: "Choose folders that contain Git repositories.")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            addRoot(url: url)
        }
        persist()
        watcher?.watch(paths: roots.map(\.path))
        refresh()
    }

    func addRoot(url: URL) {
        let path = url.standardizedFileURL.path
        if roots.contains(where: { $0.path == path }) { return }
        let bookmark = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        roots.append(ScanRoot(path: path, bookmark: bookmark))
        startAccess(url)
    }

    func removeRoot(_ root: ScanRoot) {
        guard !isDemo else { return }
        roots.removeAll { $0.id == root.id }
        persist()
        watcher?.watch(paths: roots.map(\.path))
        refresh()
    }

    func refresh() {
        scanTask?.cancel()
        if isDemo {
            snapshot = DemoCatalog.snapshot()
            isScanning = false
            return
        }
        isScanning = true
        lastError = nil
        let roots = self.roots
        let depth = scanDepth
        scanTask = Task { [weak self] in
            let coordinator = ScanCoordinator(scanner: RepositoryScanner(maxDepth: depth))
            let snapshot = await coordinator.scan(roots: roots) { progress in
                Task { @MainActor in
                    self?.progress = progress
                }
            }
            await MainActor.run {
                guard let self, !Task.isCancelled else { return }
                self.snapshot = snapshot
                self.isScanning = false
                if self.selectedCopyID == nil {
                    self.selectedCopyID = snapshot.workingCopies.first?.id
                }
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        isScanning = false
    }

    func toggleFavorite(_ copy: WorkingCopy) {
        if favorites.contains(copy.path) {
            favorites.remove(copy.path)
        } else {
            favorites.insert(copy.path)
        }
        persist()
    }

    func copyPath(_ copy: WorkingCopy) {
        guard !isDemo else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(copy.path, forType: .string)
    }

    func copyBranch(_ copy: WorkingCopy) {
        guard !isDemo else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(copy.branchLabel, forType: .string)
    }

    func reveal(_ copy: WorkingCopy) {
        guard !isDemo else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: copy.path)])
    }

    func openInEditor(_ copy: WorkingCopy) {
        guard !isDemo else { return }
        let url = URL(fileURLWithPath: copy.path)
        if !editorAppPath.isEmpty {
            let app = URL(fileURLWithPath: editorAppPath)
            NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    func openGitHub(_ copy: WorkingCopy) {
        guard !isDemo else { return }
        guard let url = copy.origin?.githubHTTPSURL else { return }
        NSWorkspace.shared.open(url)
    }

    func chooseEditor() {
        guard !isDemo else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.application]
        panel.prompt = String(localized: "Choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        editorAppPath = url.path
        persist()
    }

    func scheduleRefresh() {
        guard !isDemo, !isScanning else { return }
        refreshWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.refresh()
        }
        refreshWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func restoreAccess() {
        for index in roots.indices {
            if let data = roots[index].bookmark {
                var stale = false
                if let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale) {
                    startAccess(url)
                    if stale {
                        roots[index].bookmark = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
                    }
                    continue
                }
            }
            startAccess(URL(fileURLWithPath: roots[index].path))
        }
    }

    private func startAccess(_ url: URL) {
        if url.startAccessingSecurityScopedResource() {
            accessedURLs.append(url)
        }
    }
}
