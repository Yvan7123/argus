import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    @EnvironmentObject private var runningApps: RunningAppsObserver

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("看看这台 Mac 上有什么、什么该更新、开发工具是否齐，以及 GitHub 上流行的 Mac 软件。")
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    metric("应用", value: lib.apps.isEmpty && lib.busy != nil ? "…" : "\(lib.apps.count)", detail: "已扫描到的应用", symbol: "square.grid.2x2") {
                        workspace.appScope = .all
                        workspace.show(.apps)
                    }
                    metric("运行中", value: "\(runningEntries.count)", detail: runningDetail, symbol: "play.circle") {
                        workspace.appScope = .running
                        workspace.show(.apps)
                    }
                    metric("可用更新", value: updateValue, detail: updateDetail, symbol: "arrow.down.circle") {
                        workspace.show(.updates)
                    }
                    metric("Homebrew", value: lib.brewInstalled ? "已就绪" : "未安装", detail: lib.brewInstalled ? "可检查 cask 更新" : "安装后可管理更新", symbol: "shippingbox") {
                        workspace.show(.updates)
                    }
                    metric("开发工具", value: developerValue, detail: developerDetail, symbol: "terminal") {
                        workspace.show(.developer)
                    }
                    metric("推荐", value: discoverValue, detail: discoverDetail, symbol: "star") {
                        workspace.show(.discover)
                    }
                }
                if !lib.brewInstalled { HomebrewBanner() }
                runningStrip
                recent
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            if lib.recommendations.isEmpty { await lib.loadDiscover() }
        }
    }

    private var runningEntries: [Entry] {
        lib.apps
            .filter { runningApps.isRunning(appPath: $0.id) }
            .sorted { (lib.memoryMB[$0.id] ?? 0) > (lib.memoryMB[$1.id] ?? 0) }
    }

    private var runningDetail: String {
        let total = runningEntries.compactMap { lib.memoryMB[$0.id] }.reduce(0, +)
        if runningEntries.isEmpty { return "已扫描应用里暂无正在运行的" }
        if total > 0 { return "合计 " + MemoryFootprint.format(total) }
        return "点进去可只看正在运行的应用"
    }

    private var runningStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("正在运行").font(.headline)
                Spacer()
                Button("查看全部") {
                    workspace.appScope = .running
                    workspace.show(.apps)
                }
                .buttonStyle(.plain)
                .foregroundStyle(ShelfStyle.accent)
            }
            if runningEntries.isEmpty {
                Text("打开应用后，这里会显示图标和内存占用。")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(runningEntries.prefix(10)) { app in
                            Button {
                                workspace.appScope = .running
                                workspace.show(.apps)
                                workspace.inspector = .app(app.id)
                            } label: {
                                VStack(spacing: 6) {
                                    Image(nsImage: AppIconCache.image(for: app.id))
                                        .resizable()
                                        .frame(width: 36, height: 36)
                                    Text(app.name)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(lib.memoryMB[app.id].map { MemoryFootprint.format($0) } ?? "—")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                .frame(width: 84)
                                .padding(.vertical, 10)
                                .shelfCard()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(app.name)，\(lib.memoryLabel(for: app))")
                        }
                    }
                }
            }
        }
    }

    private var updateValue: String {
        if !lib.brewInstalled { return "—" }
        if !lib.checked { return "未检查" }
        return "\(lib.pendingUpdates.count)"
    }

    private var updateDetail: String {
        if !lib.brewInstalled { return "需要 Homebrew" }
        if !lib.checked { return "点「检查更新」读取目录" }
        return lib.pendingUpdates.isEmpty ? "Homebrew 应用已是最新" : "可在这里升级的 Homebrew 应用"
    }

    private var developerValue: String {
        guard let env = lib.developerTools else { return lib.busy == nil ? "未扫描" : "识别中" }
        return env.missingTools.isEmpty ? "齐备" : "\(env.missingTools.count) 项待处理"
    }

    private var developerDetail: String {
        guard let env = lib.developerTools else { return "打开开发环境后会识别本机工具" }
        if env.missingTools.isEmpty { return "常用工具都已检测到" }
        return env.missingTools.map(\.name).joined(separator: "、")
    }

    private var discoverValue: String {
        if lib.recommendations.isEmpty { return lib.discoverBusy ? "…" : "查看" }
        return "\(lib.recommendations.count)"
    }

    private var discoverDetail: String {
        if lib.recommendations.isEmpty { return "GitHub 流行 Mac 软件与下载" }
        if let top = DiscoverFilter.visible(lib.recommendations, query: "", category: nil).first, top.stars > 0 {
            return "当前靠前：" + top.name
        }
        return "可下载 GitHub 上的 Mac 安装包"
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近操作").font(.headline)
                Spacer()
                Button("查看全部") { workspace.show(.journal) }
                    .buttonStyle(.plain)
                    .foregroundStyle(ShelfStyle.accent)
            }
            if lib.journal.entries.isEmpty {
                Text("还没有操作记录。扫描、更新和开发环境操作会出现在这里。")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(lib.journal.entries.prefix(5))) { item in
                        Button {
                            workspace.show(.journal)
                            workspace.inspector = .activity(item.id)
                        } label: {
                            HStack(spacing: 10) {
                                outcomeIcon(item.outcome)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).foregroundStyle(.primary)
                                    Text(item.start.formatted(date: .omitted, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(item.outcome.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(item.outcome == .failed ? Color.red : Color.secondary)
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if item.id != lib.journal.entries.prefix(5).last?.id { Divider() }
                    }
                }
                .padding(.horizontal, 12)
                .shelfCard()
            }
        }
    }

    private func metric(_ title: String, value: String, detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: symbol)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(.title, design: .rounded).weight(.semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .padding(16)
            .shelfCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)，\(value)。\(detail)")
    }

    @ViewBuilder
    private func outcomeIcon(_ outcome: ActivityEntry.Outcome) -> some View {
        switch outcome {
        case .running:
            ProgressView().controlSize(.small)
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(ShelfStyle.accent)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .interrupted:
            Image(systemName: "questionmark.circle.fill").foregroundStyle(.orange)
        }
    }
}
