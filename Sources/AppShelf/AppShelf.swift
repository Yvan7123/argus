import SwiftUI

@main struct AppShelf: App {
    @StateObject private var library = Library()
    @StateObject private var workspace = Workspace()
    @StateObject private var runningApps = RunningAppsObserver()

    var body: some Scene {
        Window(ProductName.display, id: "library") {
            ShelfView()
                .environmentObject(library)
                .environmentObject(workspace)
                .environmentObject(runningApps)
                .tint(ShelfStyle.accent)
                .frame(minWidth: 1080, minHeight: 640)
                .task { await bootstrap() }
                .task(id: library.refreshSchedule) { await refreshLoop() }
        }
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandMenu("前往") {
                Button("概览") { workspace.show(.overview) }.keyboardShortcut("1")
                Button("应用") { workspace.show(.apps) }.keyboardShortcut("2")
                Button("推荐") { workspace.show(.discover) }.keyboardShortcut("3")
                Button("更新") { workspace.show(.updates) }.keyboardShortcut("4")
                Button("开发环境") { workspace.show(.developer) }.keyboardShortcut("5")
                Button("记录") { workspace.show(.journal) }.keyboardShortcut("6")
            }
            CommandMenu("应用库") {
                Button("搜索应用") {
                    if workspace.pane == .discover {
                        workspace.focusDiscoverSearch = true
                    } else {
                        workspace.show(.apps)
                        workspace.focusSearch = true
                    }
                }
                .keyboardShortcut("f")
                Button("检查更新") { Task { await library.reload(refresh: true) } }
                    .keyboardShortcut("r")
                    .disabled(library.busy != nil)
                Button("检查 Argus 更新…") { Task { await library.checkAppUpdateNow() } }
                    .disabled(library.checkingAppUpdate || library.downloadingAppUpdate)
                Button("添加扫描目录…") { Task { await library.folder() } }
                    .disabled(library.busy != nil)
                Divider()
                Button("打开所选应用") { openSelected() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selectedApp == nil)
                Button("在 Finder 中显示") { revealSelected() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                    .disabled(selectedApp == nil)
                Button("卸载所选应用…") {
                    requestUninstallSelected()
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(selectedApp?.allowsUninstall != true || library.busy != nil)
            }
        }
        Settings {
            SettingsView()
                .environmentObject(library)
                .tint(ShelfStyle.accent)
        }
    }

    private func bootstrap() async {
        await library.reload(refresh: library.refreshOnLaunch)
        if library.developerTools == nil { await library.loadDevelopers() }
        await library.checkAppReleaseIfNeeded()
    }

    private func refreshLoop() async {
        guard let interval = library.refreshSchedule.interval else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            if library.busy == nil { await library.reload(refresh: false) }
        }
    }

    private var selectedApp: Entry? {
        guard let id = workspace.selectedAppID else { return nil }
        return library.apps.first { $0.id == id }
    }

    private func openSelected() {
        guard let app = selectedApp else { return }
        library.open(app.url)
    }

    private func revealSelected() {
        guard let app = selectedApp else { return }
        library.reveal(app.url)
    }

    private func requestUninstallSelected() {
        guard let app = selectedApp else { return }
        workspace.inspector = .app(app.id)
        workspace.confirmUninstall = true
    }
}