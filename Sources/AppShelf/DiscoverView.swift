import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    @FocusState private var searching: Bool

    var body: some View {
        let visible = DiscoverFilter.visible(lib.recommendations, query: workspace.discoverQuery, category: workspace.discoverCategory)
        VStack(alignment: .leading, spacing: 0) {
            header(count: visible.count)
            searchBar
            Divider()
            if visible.isEmpty {
                emptyState
            } else {
                List(selection: $workspace.inspector) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                        row(item, rank: index + 1)
                            .tag(InspectorItem.discover(item.id))
                            .contextMenu { menu(item) }
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            if lib.recommendations.isEmpty { await lib.loadDiscover() }
        }
        .onChange(of: workspace.focusDiscoverSearch) { focused in
            if focused {
                searching = true
                workspace.focusDiscoverSearch = false
            }
        }
    }

    private func header(count: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count) 个推荐").font(.headline)
                Text(lib.discoverStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Picker("分类", selection: $workspace.discoverCategory) {
                Text("全部分类").tag(Optional<String>.none)
                ForEach(DiscoverFilter.categories(in: lib.recommendations), id: \.self) { category in
                    Text(category).tag(Optional(category))
                }
            }
            .frame(width: 140)
            Button("刷新") { Task { await lib.loadDiscover(force: true) } }
                .disabled(lib.discoverBusy)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var searchBar: some View {
        ShelfSearchBar(
            text: $workspace.discoverQuery,
            prompt: "筛选推荐",
            focused: $searching,
            onConfirm: {},
            onClear: { workspace.discoverQuery = "" }
        )
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            if lib.discoverBusy {
                ProgressView()
                Text("正在读取 GitHub 热门 Mac 软件").foregroundStyle(.secondary)
            } else {
                Image(systemName: "magnifyingglass")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text(workspace.discoverQuery.isEmpty ? "还没有可显示的推荐。" : "没有与「\(workspace.discoverQuery)」匹配的推荐。")
                    .foregroundStyle(.secondary)
                Button("刷新") { Task { await lib.loadDiscover(force: true) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ item: MacAppRecommendation, rank: Int) -> some View {
        let installed = DiscoverFilter.installedMatch(item, apps: lib.apps) != nil
        return HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .trailing)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).font(.body.weight(.medium)).lineLimit(1)
                Text(item.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if installed {
                Text("已安装")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ShelfStyle.accent.opacity(0.14), in: Capsule())
                    .foregroundStyle(ShelfStyle.accent)
            }
            if DiscoverFormat.isReleaseTag(item.latestTag) {
                Text(item.latestTag ?? "")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 64, alignment: .trailing)
            }
            Label(DiscoverFormat.stars(item.stars), systemImage: "star")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
            Text(item.category)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .trailing)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if let url = item.githubURL { lib.open(url) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.name)，\(item.category)，\(DiscoverFormat.stars(item.stars)) 星\(installed ? "，已安装" : "")")
    }

    @ViewBuilder
    private func menu(_ item: MacAppRecommendation) -> some View {
        Button("打开 GitHub") {
            if let url = item.githubURL { lib.open(url) }
        }
        Button("打开发布页") {
            if let url = item.releasesURL { lib.open(url) }
        }
        Button("下载安装包…") { workspace.pendingDiscoverDownloadID = item.id }
            .disabled(lib.discoverBusy)
    }
}
