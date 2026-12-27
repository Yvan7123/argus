import SwiftUI
import AppKit

struct ShelfView: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    @EnvironmentObject private var runningApps: RunningAppsObserver
    @FocusState private var searching: Bool

    var body: some View {
        splitView
        .onChange(of: workspace.focusSearch) { focused in
            if focused {
                searching = true
                workspace.focusSearch = false
            }
        }
        .alert("操作未完成", isPresented: Binding(get: { lib.failure != nil }, set: { if !$0 { lib.failure = nil } })) {
            Button("好") { lib.failure = nil }
        } message: { Text(lib.failure ?? "") }
        .alert(uninstallTitle, isPresented: $workspace.confirmUninstall) {
            Button("取消", role: .cancel) {}
            Button(selectedApp?.channel == .brew ? "卸载软件包" : "移到废纸篓", role: .destructive) {
                if let app = selectedApp {
                    workspace.inspector = nil
                    Task { await lib.uninstall(app) }
                }
            }
        } message: {
            Text((selectedApp?.uninstallMessage ?? "") + "\n\n" + (selectedApp?.id ?? ""))
        }
        .alert(upgradeTitle, isPresented: Binding(get: { workspace.pendingUpgradeID != nil }, set: { if !$0 { workspace.pendingUpgradeID = nil } })) {
            Button("取消", role: .cancel) { workspace.pendingUpgradeID = nil }
            Button("更新") {
                if let id = workspace.pendingUpgradeID, let app = lib.apps.first(where: { $0.id == id }) {
                    Task { await lib.upgrade(app) }
                }
                workspace.pendingUpgradeID = nil
            }
        } message: {
            Text(upgradeMessage)
        }
        .alert("更新全部 Homebrew 应用？", isPresented: $workspace.confirmUpdateAll) {
            Button("取消", role: .cancel) {}
            Button("全部更新") { Task { await lib.upgradeAll() } }
        } message: {
            Text(updateAllMessage)
        }
        .alert(formulaTitle, isPresented: Binding(get: { workspace.pendingFormula != nil }, set: { if !$0 { workspace.pendingFormula = nil } }), presenting: workspace.pendingFormula) { item in
            Button("取消", role: .cancel) {}
            Button("继续") { Task { await lib.manageFormula(item) } }
        } message: { item in
            Text("Homebrew 将刷新目录并" + (item.path == nil ? "安装 " : "升级 ") + (item.formula ?? item.name) + " 及所需依赖。" + (item.formula == "openjdk" ? " 此软件包跟随最新稳定版，可能跨 Java 主版本。" : ""))
        }
        .alert(nodeTitle, isPresented: Binding(get: { workspace.pendingNode != nil }, set: { if !$0 { workspace.pendingNode = nil } })) {
            Button("取消", role: .cancel) {}
            Button("设为默认") {
                if let version = workspace.pendingNode {
                    Task {
                        await lib.changeDeveloper("切换 Node 默认版本至 " + version) { report in
                            let resolved = try DeveloperTools.nvm(version)
                            report("nvm alias default → " + resolved + "\n")
                        }
                    }
                }
                workspace.pendingNode = nil
            }
        } message: {
            Text("之后新打开并加载 nvm 的终端会使用 Node \(workspace.pendingNode ?? "")。已经打开的终端可运行 nvm use default。")
        }
        .alert("下载「\(pendingDiscover?.name ?? "推荐应用")」？", isPresented: Binding(get: { workspace.pendingDiscoverDownloadID != nil }, set: { if !$0 { workspace.pendingDiscoverDownloadID = nil } })) {
            Button("取消", role: .cancel) { workspace.pendingDiscoverDownloadID = nil }
            Button("下载") {
                if let item = pendingDiscover {
                    Task { await lib.downloadRecommendation(item) }
                }
                workspace.pendingDiscoverDownloadID = nil
            }
        } message: {
            Text(discoverDownloadMessage)
        }
        .alert("通过 Homebrew 安装「\(pendingDiscover?.name ?? "推荐应用")」？", isPresented: Binding(get: { workspace.pendingDiscoverCaskID != nil }, set: { if !$0 { workspace.pendingDiscoverCaskID = nil } })) {
            Button("取消", role: .cancel) { workspace.pendingDiscoverCaskID = nil }
            Button("安装") {
                if let item = pendingDiscover {
                    Task { await lib.installRecommendationCask(item) }
                }
                workspace.pendingDiscoverCaskID = nil
            }
        } message: {
            Text("将执行 brew install --cask " + (pendingDiscover?.cask ?? "") + "。")
        }
        .alert("下载 Argus 新版本？", isPresented: $lib.showSelfUpdateConfirm) {
            Button("取消", role: .cancel) { lib.showSelfUpdateConfirm = false }
            Button("打开发布页") { lib.openSelfUpdateInstructions() }
            Button("下载") { Task { await lib.downloadAppUpdate() } }
        } message: {
            if let release = lib.availableAppRelease {
                Text("当前 \(lib.currentVersion) → \(release.version)。将下载安装包到「下载」文件夹。Argus 不会自动替换自身，解压后请手动替换 Argus.app。")
            }
        }
    }

    @ViewBuilder
    private var splitView: some View {
        if workspace.detailMatchesPane {
            NavigationSplitView {
                sidebar
            } content: {
                content
                    .navigationSplitViewColumnWidth(min: 460, ideal: 620)
            } detail: {
                InspectorView()
                    .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 420)
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            NavigationSplitView {
                sidebar
            } detail: {
                content
            }
            .navigationSplitViewStyle(.balanced)
        }
    }

    private func appsCountLabel(_ count: Int) -> String {
        switch workspace.appScope {
        case .all: return "\(count) 个应用"
        case .running: return "\(count) 个运行中"
        case .updates: return "\(count) 个可更新"
        }
    }

    private var selectedApp: Entry? {
        guard let id = workspace.selectedAppID else { return nil }
        return lib.apps.first { $0.id == id }
    }

    private var pendingDiscover: MacAppRecommendation? {
        let id = workspace.pendingDiscoverDownloadID ?? workspace.pendingDiscoverCaskID
        guard let id else { return nil }
        return lib.recommendations.first { $0.id == id }
    }

    private var discoverDownloadMessage: String {
        guard let item = pendingDiscover else { return "将从 GitHub 下载安装包到「下载」文件夹。" }
        if let name = item.downloadName {
            return item.name + " 将下载 " + name + " 到「下载」文件夹。这是第三方软件，请确认来源后再打开。"
        }
        return item.name + " 将从 GitHub 获取最新 Mac 安装包，并保存到「下载」文件夹。这是第三方软件，请确认来源后再打开。"
    }

    private var uninstallTitle: String {
        "卸载「" + (selectedApp?.name ?? "应用") + "」？"
    }

    private var formulaTitle: String {
        "确认" + ((workspace.pendingFormula?.path == nil) ? "安装" : "升级") + "？"
    }

    private var nodeTitle: String {
        "将 Node \(workspace.pendingNode ?? "") 设为默认？"
    }

    private var pendingUpgradeApp: Entry? {
        guard let id = workspace.pendingUpgradeID else { return nil }
        return lib.apps.first { $0.id == id }
    }

    private var upgradeTitle: String {
        "更新「" + (pendingUpgradeApp?.name ?? "应用") + "」？"
    }

    private var upgradeMessage: String {
        guard let app = pendingUpgradeApp, let token = app.token, let next = lib.updates[token] else {
            return "将通过 Homebrew 升级这个应用。"
        }
        return app.name + " 将从 " + app.version + " 更新到 " + next + "。"
    }

    private var updateAllMessage: String {
        let names = lib.pendingUpdates.prefix(8).map(\.name)
        let extra = lib.pendingUpdates.count > 8 ? " 等 \(lib.pendingUpdates.count) 个应用" : ""
        return "将依次通过 Homebrew 升级：\n" + names.joined(separator: "、") + extra + "。\n需要交互授权的安装程序可能失败，诊断会留在记录里。"
    }

    private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    private var sidebar: some View {
        List(selection: Binding(
            get: { Optional(workspace.pane) },
            set: { if let pane = $0 { workspace.show(pane) } }
        )) {
            Section {
                ForEach(Pane.allCases) { pane in
                    sidebarRow(pane)
                        .tag(pane)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) {
                Seagull().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(ProductName.chinese).font(.headline)
                    Text(ProductName.tagline).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.primary)
                .help("设置（自动扫描间隔等）")
                .accessibilityLabel("设置")
                if lib.busy != nil { ProgressView().controlSize(.small) }
                else { Circle().fill(lib.checked ? ShelfStyle.accent : Color.orange).frame(width: 7, height: 7) }
                Text(lib.busy ?? lib.status)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 260)
    }

    @ViewBuilder
    private var content: some View {
        contentPane
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .safeAreaInset(edge: .top, spacing: 0) {
                releaseBannerInset
            }
            .modifier(AppsSearchChrome(
                pane: workspace.pane,
                query: $workspace.query,
                confirmedQuery: workspace.confirmedAppQuery,
                searching: $searching,
                onConfirm: { workspace.confirmAppSearch() },
                onClear: { workspace.clearAppSearch() }
            ))
            .navigationTitle(workspace.pane.title)
            .toolbar { toolbar }
    }

    @ViewBuilder
    private var contentPane: some View {
        switch workspace.pane {
        case .overview:
            OverviewView()
        case .apps:
            appBrowser(onlyUpdates: false)
        case .discover:
            DiscoverView()
        case .updates:
            appBrowser(onlyUpdates: true)
        case .developer:
            DeveloperView()
        case .journal:
            JournalList(journal: lib.journal, selection: $workspace.inspector)
        }
    }

    @ViewBuilder
    private var releaseBannerInset: some View {
        if let release = lib.availableAppRelease {
            SelfUpdateBanner(
                release: release,
                onUpdate: { lib.beginSelfUpdateFlow() },
                onDismiss: { lib.dismissAppRelease() }
            )
        }
    }

    @ViewBuilder
    private func sidebarRow(_ pane: Pane) -> some View {
        let label = Label(pane.title, systemImage: pane.symbol)
        if pane == .updates, lib.pendingUpdates.count > 0 {
            label.badge(lib.pendingUpdates.count)
        } else {
            label
        }
    }

    private func appBrowser(onlyUpdates: Bool) -> some View {
        let filterQuery = onlyUpdates ? "" : workspace.confirmedAppQuery
        let visible = Browse.sorted(
            Browse.visible(
                lib.apps,
                query: filterQuery,
                source: onlyUpdates ? nil : workspace.source,
                updates: lib.updates,
                updatingID: lib.updatingApp,
                onlyUpdates: onlyUpdates || workspace.appScope == .updates,
                onlyRunning: !onlyUpdates && workspace.appScope == .running,
                runningPaths: runningApps.paths
            ),
            by: workspace.sort
        )
        return VStack(alignment: .leading, spacing: 0) {
            paneHeaderBar {
                if onlyUpdates {
                    updatesHeader
                } else {
                    appsHeader(count: visible.count)
                }
            }
            if !onlyUpdates {
                appScopeBar
            }
            Divider()
            if visible.isEmpty {
                emptyState(onlyUpdates: onlyUpdates, filterQuery: filterQuery)
            } else {
                List(selection: $workspace.inspector) {
                    ForEach(visible) { app in
                        AppListRow(
                            app: app,
                            updateVersion: app.token.flatMap { lib.updates[$0] },
                            isUpdating: lib.updatingApp == app.id,
                            memoryText: lib.memoryMB[app.id].map { MemoryFootprint.format($0) },
                            isRunning: runningApps.isRunning(appPath: app.id)
                        )
                        .tag(InspectorItem.app(app.id))
                        .contextMenu { appMenu(app) }
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func paneHeaderBar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56, alignment: .leading)
            .padding(.horizontal, 16)
            .clipped()
    }

    private var appScopeBar: some View {
        HStack(spacing: 8) {
            ForEach(AppScope.allCases) { scope in
                Button(scope.rawValue) { workspace.appScope = scope }
                    .buttonStyle(.plain)
                    .font(.caption.weight(workspace.appScope == scope ? .semibold : .regular))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(workspace.appScope == scope ? ShelfStyle.accent.opacity(0.16) : Color.clear, in: Capsule())
                    .foregroundStyle(workspace.appScope == scope ? ShelfStyle.accent : Color.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func appsHeader(count: Int) -> some View {
        HStack(spacing: 12) {
            Text(appsCountLabel(count)).foregroundStyle(.secondary)
            Spacer()
            Picker("来源", selection: $workspace.source) {
                Text("全部来源").tag(Optional<Channel>.none)
                ForEach(Channel.allCases, id: \.self) { channel in
                    Text(channel.rawValue).tag(Optional(channel))
                }
            }
            .frame(width: 140)
            Picker("排序", selection: $workspace.sort) {
                ForEach(AppSort.allCases) { sort in
                    Text(sort.rawValue).tag(sort)
                }
            }
            .frame(width: 100)
        }
    }

    private var updatesHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(lib.checked ? "\(lib.pendingUpdates.count) 个 Homebrew 更新" : "尚未检查更新")
                    .font(.headline)
                    .lineLimit(1)
                Text(updatesHeaderSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            if !lib.brewInstalled {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("未检测到 Homebrew")
            }
            Button("全部更新…") { workspace.confirmUpdateAll = true }
                .disabled(lib.busy != nil || lib.pendingUpdates.isEmpty)
        }
    }

    private var updatesHeaderSubtitle: String {
        if !lib.brewInstalled { return "未检测到 Homebrew，无法列出 cask 更新" }
        return "仅 Homebrew 应用；未列出不代表已是最新版"
    }

    private func emptyState(onlyUpdates: Bool, filterQuery: String = "") -> some View {
        VStack(spacing: 12) {
            Image(systemName: filterQuery.isEmpty ? (onlyUpdates ? "checkmark.circle" : "tray") : "magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(emptyText(onlyUpdates: onlyUpdates, filterQuery: filterQuery))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            if onlyUpdates && lib.brewInstalled {
                Button("检查更新") { Task { await lib.reload(refresh: true) } }
                    .disabled(lib.busy != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func emptyText(onlyUpdates: Bool, filterQuery: String) -> String {
        if !filterQuery.isEmpty { return "没有与「\(filterQuery)」匹配的应用" }
        if let busy = lib.busy { return busy }
        if !onlyUpdates, workspace.appScope == .running { return "当前没有正在运行的已扫描应用。" }
        if !onlyUpdates, workspace.appScope == .updates { return "当前没有可更新的应用。" }
        if onlyUpdates {
            if !lib.brewInstalled { return "未检测到 Homebrew，因此无法列出 cask 更新。" }
            return lib.checked ? "当前没有可用的 Homebrew 应用更新。" : "点「检查更新」后，可升级的 Homebrew 应用会出现在这里。"
        }
        return "此分类中没有应用"
    }

    @ViewBuilder
    private func appMenu(_ app: Entry) -> some View {
        Button("打开") { lib.open(app.url) }
        Button("在 Finder 中显示") { lib.reveal(app.url) }
        Button("拷贝路径") { lib.copy(app.id, label: "路径") }
        if let token = app.token, lib.updates[token] != nil {
            Button("更新…") { workspace.pendingUpgradeID = app.id }
                .disabled(lib.busy != nil)
        }
        if app.allowsUninstall {
            Divider()
            Button("卸载…", role: .destructive) {
                workspace.inspector = .app(app.id)
                workspace.confirmUninstall = true
            }
            .disabled(lib.busy != nil)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Button {
                Task { await lib.folder() }
            } label: {
                Label("添加扫描目录", systemImage: "folder.badge.plus")
            }
            .disabled(lib.busy != nil)
            .help("添加扫描目录")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task { await lib.reload(refresh: true) }
            } label: {
                Label("检查更新", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(lib.busy != nil)
            .help("重新扫描并检查 Homebrew 更新")
        }
        ToolbarItem(placement: .primaryAction) {
            UpdateActivityToolbarButton()
        }
    }

}

private struct AppListRow: View {
    let app: Entry
    let updateVersion: String?
    let isUpdating: Bool
    let memoryText: String?
    let isRunning: Bool

    @EnvironmentObject private var lib: Library

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Image(nsImage: AppIconCache.image(for: app.id))
                    .resizable()
                    .frame(width: 32, height: 32)
                if isRunning {
                    Circle()
                        .fill(ShelfStyle.accent)
                        .frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(.background, lineWidth: 1.5))
                        .offset(x: 1, y: 1)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(app.name).font(.body.weight(.medium)).lineLimit(1)
                HStack(spacing: 6) {
                    Text(app.version + (updateVersion.map { " → " + $0 } ?? ""))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(updateVersion == nil ? Color.secondary : ShelfStyle.accent)
                        .lineLimit(1)
                    if let memoryText {
                        Text(memoryText)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            Spacer()
            launchControls
            if isUpdating {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("更新中")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else if updateVersion != nil {
                Text("可更新")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ShelfStyle.accent.opacity(0.14), in: Capsule())
                    .foregroundStyle(ShelfStyle.accent)
            }
            Label(app.channel.rawValue, systemImage: app.channel.symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)
                .frame(width: 96, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var launchControls: some View {
        if isRunning {
            HStack(spacing: 6) {
                Text("已打开")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Button {
                    lib.quit(app: app)
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .accessibilityLabel("退出")
                .help("退出该应用")
            }
        } else {
            Button {
                lib.open(app.url)
            } label: {
                Image(systemName: "arrow.up.forward.app")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(ShelfStyle.accent)
            .accessibilityLabel("打开")
            .help("打开应用（单击行仅选中详情）")
        }
    }
}

private struct AppsSearchChrome: ViewModifier {
    let pane: Pane
    @Binding var query: String
    let confirmedQuery: String
    var searching: FocusState<Bool>.Binding
    var onConfirm: () -> Void
    var onClear: () -> Void

    func body(content: Content) -> some View {
        if pane == .apps {
            content.safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    ShelfSearchBar(
                        text: $query,
                        prompt: "搜索应用",
                        focused: searching,
                        onConfirm: onConfirm,
                        onClear: onClear
                    )
                    if !confirmedQuery.isEmpty {
                        HStack {
                            Text("正在显示与「\(confirmedQuery)」匹配的应用")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("清除筛选") { onClear() }
                                .font(.caption)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                    }
                }
                .background(.bar)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(.separator.opacity(0.55)).frame(height: 1)
                }
            }
        } else {
            content
        }
    }
}
