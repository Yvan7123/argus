import Foundation

enum AppSort: String, CaseIterable, Identifiable {
    case name = "名称"
    case version = "版本"
    case source = "来源"
    var id: String { rawValue }
}

enum AppScope: String, CaseIterable, Identifiable {
    case all = "全部"
    case running = "运行中"
    case updates = "可更新"
    var id: String { rawValue }
}

enum Browse {
    static func matches(_ fields: [String], query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        return fields.contains { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    static func matches(_ app: Entry, query: String) -> Bool {
        matches([app.name, app.version, app.identifier, app.id], query: query)
    }

    static func matches(_ tool: ToolInstall, query: String) -> Bool {
        matches([tool.name, tool.version, tool.source, tool.path ?? "", tool.formula ?? ""], query: query)
    }

    static func visible(
        _ apps: [Entry],
        query: String,
        source: Channel?,
        updates: [String: String],
        updatingID: String?,
        onlyUpdates: Bool,
        onlyRunning: Bool = false,
        runningPaths: Set<String> = []
    ) -> [Entry] {
        apps.filter { app in
            if let source, app.channel != source { return false }
            if onlyUpdates {
                let listed = updatingID == app.id || app.token.flatMap { updates[$0] } != nil
                if !listed { return false }
            }
            if onlyRunning {
                let path = RunningApps.normalizedBundlePath(app.id)
                if !runningPaths.contains(path) { return false }
            }
            return matches(app, query: query)
        }
    }

    static func sorted(_ apps: [Entry], by sort: AppSort) -> [Entry] {
        apps.sorted { lhs, rhs in
            switch sort {
            case .name:
                return nameOrder(lhs, rhs)
            case .version:
                let order = lhs.version.localizedStandardCompare(rhs.version)
                if order == .orderedSame { return nameOrder(lhs, rhs) }
                return order == .orderedDescending
            case .source:
                let left = Channel.allCases.firstIndex(of: lhs.channel) ?? 0
                let right = Channel.allCases.firstIndex(of: rhs.channel) ?? 0
                if left == right { return nameOrder(lhs, rhs) }
                return left < right
            }
        }
    }

    private static func nameOrder(_ lhs: Entry, _ rhs: Entry) -> Bool {
        lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }
}

enum ShelfFolders {
    static func add(_ path: String, to existing: [String]) -> [String] {
        let cleaned = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !existing.contains(cleaned) else { return existing }
        return existing + [cleaned]
    }

    static func remove(_ path: String, from existing: [String]) -> [String] {
        existing.filter { $0 != path }
    }
}
