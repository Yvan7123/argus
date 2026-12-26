import SwiftUI

struct DeveloperView: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !lib.brewInstalled {
                HomebrewBanner().padding(.horizontal, 16).padding(.top, 12)
            }
            summary
            Picker("类别", selection: $workspace.developerTab) {
                Text("常用工具").tag("常用工具")
                Text("Node · nvm").tag("Node · nvm")
                Text("Java").tag("Java")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            Divider()
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task(id: lib.busy == nil && lib.developerTools == nil) {
            if lib.developerTools == nil && lib.busy == nil { await lib.loadDevelopers() }
        }
    }

    private var summary: some View {
        HStack(spacing: 16) {
            if let env = lib.developerTools {
                Label(env.missingTools.isEmpty ? "常用工具齐备" : "\(env.missingTools.count) 项未检测到", systemImage: env.missingTools.isEmpty ? "checkmark.circle" : "exclamationmark.circle")
                if !env.defaultNode.isEmpty {
                    Label("Node \(env.defaultNode)", systemImage: "n.circle")
                }
                Label("\(env.jdks.count) 个 JDK", systemImage: "cup.and.saucer")
            } else {
                Text(lib.busy ?? "尚未识别开发环境")
            }
            Spacer()
            Button("刷新") { Task { await lib.loadDevelopers() } }
                .disabled(lib.busy != nil)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    @ViewBuilder
    private var content: some View {
        if let env = lib.developerTools {
            if workspace.developerTab == "常用工具" {
                toolList(env.tools)
            } else if workspace.developerTab == "Node · nvm" {
                nodeList(env)
            } else {
                javaList(env)
            }
        } else {
            VStack(spacing: 12) {
                ProgressView()
                Text("正在识别本机开发环境").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func toolList(_ tools: [ToolInstall]) -> some View {
        Group {
            if tools.isEmpty {
                empty("没有可显示的工具。")
            } else {
                List(selection: $workspace.inspector) {
                    ForEach(tools) { item in
                        toolRow(item)
                            .tag(InspectorItem.tool(item.id))
                            .contextMenu {
                                if let path = item.path {
                                    Button("拷贝路径") { lib.copy(path, label: "路径") }
                                    Button("在 Finder 中显示") { lib.reveal(URL(fileURLWithPath: path)) }
                                }
                                if item.formula != nil {
                                    Button(item.path == nil ? "安装…" : "检查并升级…") { workspace.pendingFormula = item }
                                    .disabled(lib.busy != nil || Inventory.brew == nil)
                                }
                            }
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func nodeList(_ env: DeveloperTools) -> some View {
        let versions = env.nodes
        return Group {
            if env.nodes.isEmpty {
                empty("未发现 nvm 管理的本地 Node 版本。安装 nvm 并把版本放在 ~/.nvm 后，这里会列出来。")
            } else if versions.isEmpty {
                empty("没有匹配的 Node 版本。")
            } else {
                List(selection: $workspace.inspector) {
                    ForEach(versions, id: \.self) { version in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Node \(version)").font(.body.weight(.medium))
                                Text(version == env.defaultNode ? "默认版本" : "已安装")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if version == env.defaultNode {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(ShelfStyle.accent)
                            } else {
                                Button("设为默认…") { workspace.pendingNode = version }
                                .disabled(lib.busy != nil)
                            }
                        }
                        .padding(.vertical, 4)
                        .tag(InspectorItem.node(version))
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func javaList(_ env: DeveloperTools) -> some View {
        let missingOpenJDK = !env.jdks.contains { $0.formula == "openjdk" }
        let rows = (missingOpenJDK ? [ToolInstall(name: "OpenJDK", version: "Homebrew 稳定版", path: nil, source: "", formula: "openjdk")] : []) + env.jdks
        let visible = rows
        return Group {
            if visible.isEmpty {
                empty("未发现 JDK。")
            } else {
                List(selection: $workspace.inspector) {
                    ForEach(visible) { item in
                        toolRow(item).tag(InspectorItem.tool(item.id))
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func toolRow(_ item: ToolInstall) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.path == nil ? "circle.dashed" : "checkmark.circle.fill")
                .foregroundStyle(item.path == nil ? Color.orange : ShelfStyle.accent)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.name).font(.body.weight(.medium))
                    Text(item.version).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text(item.path == nil ? "未检测到" : (item.source + (item.path.map { " · " + $0 } ?? "")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if item.formula != nil {
                Button(item.path == nil ? "安装…" : "升级…") { workspace.pendingFormula = item }
                .disabled(lib.busy != nil || Inventory.brew == nil)
            }
        }
        .padding(.vertical, 4)
    }

    private func empty(_ text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "terminal").font(.largeTitle).foregroundStyle(.secondary)
            Text(text).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
