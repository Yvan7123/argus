import SwiftUI

struct InspectorView: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace

    var body: some View {
        Group {
            switch workspace.inspector {
            case .app(let id):
                if let app = lib.apps.first(where: { $0.id == id }) {
                    AppInspector(app: app)
                } else {
                    placeholder("这个应用已不在列表中。")
                }
            case .tool(let id):
                if let tool = tool(id: id) {
                    ToolInspector(tool: tool)
                } else {
                    placeholder("这个工具已不在列表中。")
                }
            case .node(let version):
                NodeInspector(version: version)
            case .discover(let id):
                if let item = lib.recommendations.first(where: { $0.id == id }) {
                    DiscoverInspector(item: item)
                } else {
                    placeholder("这个推荐已不在列表中。")
                }
            case .activity(let id):
                if let item = lib.journal.entries.first(where: { $0.id == id }) {
                    ActivityInspector(item: item)
                } else {
                    placeholder("这条记录已不在列表中。")
                }
            case nil:
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    workspace.clearDetail()
                } label: {
                    Image(systemName: "xmark")
                }
                .help("关闭详情")
                .accessibilityLabel("关闭详情")
            }
        }
    }

    private func tool(id: String) -> ToolInstall? {
        guard let env = lib.developerTools else { return nil }
        return (env.tools + env.jdks).first { $0.id == id }
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct AppInspector: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    @EnvironmentObject private var runningApps: RunningAppsObserver
    let app: Entry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    Image(nsImage: AppIconCache.image(for: app.id))
                        .resizable()
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(.title2.weight(.semibold))
                        Text(app.version).foregroundStyle(.secondary)
                        Label(app.channel.rawValue, systemImage: app.channel.symbol)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if runningApps.isRunning(appPath: app.id) {
                            Text("已打开")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(ShelfStyle.accent)
                        }
                    }
                }
                if let update = app.token.flatMap({ lib.updates[$0] }) {
                    Text("可更新到 \(update)")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(ShelfStyle.accent)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(ShelfStyle.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 10) {
                    field("内存占用", lib.memoryLabel(for: app), copy: nil)
                    field("标识符", app.identifier.isEmpty ? "—" : app.identifier, copy: app.identifier.isEmpty ? nil : app.identifier)
                    field("位置", app.id, copy: app.id)
                }
                Text(guidance)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                actionButtons
            }
            .padding(20)
        }
        .task(id: app.id) {
            lib.refreshMemory(forAppPath: app.id)
        }
    }

    private var guidance: String {
        switch app.channel {
        case .direct: return "请在应用菜单中检查更新，或使用开发者提供的安装程序。"
        case .store: return "在 App Store 的更新页面查看并安装新版。"
        case .system: return "这个应用随 macOS 软件更新一起维护。"
        case .brew:
            return app.token.flatMap { lib.updates[$0] }.map { "Homebrew 提供新版 " + $0 } ?? (lib.checked ? "本地 Homebrew 目录未列出可用更新。" : "等待检查 Homebrew 更新。")
        }
    }

  @ViewBuilder
    private var actionButtons: some View {
        VStack(spacing: 8) {
            if runningApps.isRunning(appPath: app.id) {
                Button("切换到应用") { lib.open(app.url) }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                Button("退出") { lib.quit(app: app) }
                    .frame(maxWidth: .infinity)
            } else {
                Button("打开应用") { lib.open(app.url) }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
            }
            Button("在 Finder 中显示") { lib.reveal(app.url) }
                .frame(maxWidth: .infinity)
            if app.channel == .store {
                Button("前往 App Store") { lib.open(URL(string: "macappstore://showUpdatesPage")!) }
                    .frame(maxWidth: .infinity)
            } else if app.channel == .system {
                Button("打开软件更新") { lib.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!) }
                    .frame(maxWidth: .infinity)
            } else if let token = app.token, lib.updates[token] != nil {
                Button(lib.updatingApp == app.id ? "更新中…" : "更新…") {
                    workspace.pendingUpgradeID = app.id
                }
                .disabled(lib.busy != nil)
                .frame(maxWidth: .infinity)
            }
            if app.allowsUninstall {
                Button("卸载…", role: .destructive) {
                    requestUninstall(app)
                }
                .disabled(lib.busy != nil)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func requestUninstall(_ app: Entry) {
        workspace.confirmUninstall = true
    }

    private func field(_ title: String, _ value: String, copy: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .top) {
                Text(value)
                    .textSelection(.enabled)
                    .lineLimit(3)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                if let copy {
                    Button { lib.copy(copy, label: title) } label: { Image(systemName: "doc.on.doc") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("拷贝\(title)")
                }
            }
        }
    }
}

private struct ToolInspector: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    let tool: ToolInstall

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(tool.name).font(.title2.weight(.semibold))
                Text(tool.version).foregroundStyle(.secondary)
                if tool.path == nil {
                    Text("未检测到。可以通过 Homebrew 安装。").foregroundStyle(.secondary)
                } else {
                    Text(tool.source.isEmpty ? "已安装" : tool.source).font(.caption).foregroundStyle(.secondary)
                }
                if let path = tool.path {
                    Text(path).textSelection(.enabled).lineLimit(4).truncationMode(.middle)
                    Button("拷贝路径") { lib.copy(path, label: "路径") }
                    Button("在 Finder 中显示") { lib.reveal(URL(fileURLWithPath: path)) }
                }
                if let formula = tool.formula {
                    Button(tool.path == nil ? "安装 \(formula)…" : "检查并升级 \(formula)…") {
                        workspace.pendingFormula = tool
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(lib.busy != nil || Inventory.brew == nil)
                }
            }
            .padding(20)
        }
    }
}

private struct DiscoverInspector: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    let item: MacAppRecommendation

    var body: some View {
        let installed = DiscoverFilter.installedMatch(item, apps: lib.apps)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(item.name).font(.title2.weight(.semibold))
                Text(item.repo).foregroundStyle(.secondary)
                Text(item.summary)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 10) {
                    field("分类", item.category)
                    field("星标", DiscoverFormat.stars(item.stars))
                    field("语言", item.language.isEmpty ? "—" : item.language)
                    field("最新版本", DiscoverFormat.latestVersion(item.latestTag))
                    field("安装包", item.downloadName ?? "尚未找到 Mac 安装包")
                    field("大小", DiscoverFormat.size(item.downloadSize))
                    field("本机", installed == nil ? "未安装" : "已安装")
                }
                Text("推荐来自 GitHub 公开仓库。下载的是第三方软件，打开前请确认来源。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 8) {
                    Button(item.downloadName == nil ? "下载 Mac 安装包" : "下载 \(item.downloadName!)") {
                        requestDownload()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(lib.discoverBusy)
                    .frame(maxWidth: .infinity)
                    if let installed {
                        Button("打开已安装的应用") { lib.open(installed.url) }
                            .frame(maxWidth: .infinity)
                    } else if item.cask != nil, lib.brewInstalled {
                        Button("通过 Homebrew 安装…") { requestCask() }
                            .disabled(lib.busy != nil)
                            .frame(maxWidth: .infinity)
                    }
                    Button("打开 GitHub") {
                        if let url = item.githubURL { lib.open(url) }
                    }
                    .frame(maxWidth: .infinity)
                    Button("打开发布页") {
                        if let url = item.releasesURL { lib.open(url) }
                    }
                    .frame(maxWidth: .infinity)
                    if let homepage = item.homepageURL {
                        Button("打开网站") { lib.open(homepage) }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(20)
        }
        .task(id: item.id) {
            if item.latestTag == nil { await lib.refreshDiscoverRelease(item.id) }
        }
    }

    private func requestDownload() {
        workspace.pendingDiscoverDownloadID = item.id
    }

    private func requestCask() {
        workspace.pendingDiscoverCaskID = item.id
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }
}

private struct NodeInspector: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    let version: String

    var body: some View {
        let isDefault = lib.developerTools?.defaultNode == version
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Node \(version)").font(.title2.weight(.semibold))
                Text(isDefault ? "当前默认版本" : "已通过 nvm 安装").foregroundStyle(.secondary)
                Button("拷贝 nvm use 命令") { lib.copy("nvm use \(version)", label: "命令") }
                if !isDefault {
                    Button("设为默认…") {
                        workspace.pendingNode = version
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(lib.busy != nil)
                }
            }
            .padding(20)
        }
    }
}

private struct ActivityInspector: View {
    @EnvironmentObject private var lib: Library
    let item: ActivityEntry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.title).font(.title3.weight(.semibold))
                Text(item.outcome.rawValue).foregroundStyle(item.outcome == .failed ? Color.red : Color.secondary)
                if !item.output.isEmpty {
                    Text(verbatim: item.output.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
            }
            .padding(20)
        }
    }
}