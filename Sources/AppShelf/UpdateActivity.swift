import SwiftUI

enum InProgressUpdate {
    static func matches(title: String) -> Bool {
        title.hasPrefix("更新 ") || title.hasPrefix("升级 ") || title.hasPrefix("安装 ")
    }
}

extension Library {
    var activeUpdateTasks: [ActivityEntry] {
        journal.entries.filter { $0.outcome == .running && InProgressUpdate.matches(title: $0.title) }
    }

    var activeUpdateCount: Int { activeUpdateTasks.count }

    var recentUpdateJournalEntries: [ActivityEntry] {
        journal.entries.filter { InProgressUpdate.matches(title: $0.title) }.prefix(5).map { $0 }
    }
}

struct UpdateActivityToolbarButton: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace
    @State private var showPopover = false

    private var count: Int { lib.activeUpdateCount }

    var body: some View {
        Button {
            showPopover = !showPopover
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "arrow.down.circle")
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 17, weight: .medium))
                if count > 0 {
                    Text(count > 99 ? "99+" : "\(count)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, count > 9 ? 4 : 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.red))
                        .overlay(Capsule().strokeBorder(.background, lineWidth: 1.5))
                        .offset(x: 7, y: -5)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 28, height: 22)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPopover, arrowEdge: .top) {
            UpdateActivityPopover()
                .frame(width: 320)
        }
        .help(count > 0 ? "进行中的更新：\(count) 项" : "查看更新活动")
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if count > 0 { return "进行中的更新，\(count) 项" }
        return "更新活动，当前没有进行中的更新"
    }
}

private struct UpdateActivityPopover: View {
    @EnvironmentObject private var lib: Library
    @EnvironmentObject private var workspace: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("更新活动").font(.headline)
            if lib.activeUpdateTasks.isEmpty {
                Text("当前没有进行中的更新。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if !lib.recentUpdateJournalEntries.isEmpty {
                    Text("最近更新").font(.subheadline.weight(.medium)).padding(.top, 4)
                    ForEach(lib.recentUpdateJournalEntries) { item in
                        recentRow(item)
                    }
                }
            } else {
                ForEach(lib.activeUpdateTasks) { item in
                    activeRow(item)
                }
            }
            Divider()
            HStack {
                Button("前往更新") {
                    workspace.show(.updates)
                }
                Spacer()
                Button("查看记录") {
                    workspace.show(.journal)
                    if let id = lib.activeUpdateTasks.first?.id ?? lib.recentUpdateJournalEntries.first?.id {
                        workspace.inspector = .activity(id)
                    }
                }
            }
            .controlSize(.small)
        }
        .padding(14)
    }

    private func activeRow(_ item: ActivityEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(item.title).font(.callout.weight(.medium))
                Spacer(minLength: 0)
            }
            if !item.output.isEmpty {
                Text(verbatim: String(item.output.suffix(120)).trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func recentRow(_ item: ActivityEntry) -> some View {
        HStack {
            Image(systemName: item.outcome == .failed ? "xmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(item.outcome == .failed ? Color.red : ShelfStyle.accent)
                .font(.caption)
            Text(item.title).font(.caption)
            Spacer()
            Text(item.outcome.rawValue).font(.caption2).foregroundStyle(.secondary)
        }
    }
}