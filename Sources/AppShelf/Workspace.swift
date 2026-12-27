import Foundation

enum Pane: String, CaseIterable, Identifiable, Hashable {
    case overview, apps, discover, updates, developer, journal
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "概览"
        case .apps: return "应用"
        case .discover: return "推荐"
        case .updates: return "更新"
        case .developer: return "开发环境"
        case .journal: return "记录"
        }
    }
    var symbol: String {
        switch self {
        case .overview: return "rectangle.grid.2x2"
        case .apps: return "square.grid.2x2"
        case .discover: return "star"
        case .updates: return "arrow.down.circle"
        case .developer: return "terminal"
        case .journal: return "list.bullet.rectangle"
        }
    }
}

enum InspectorItem: Hashable {
    case app(String)
    case tool(String)
    case node(String)
    case discover(String)
    case activity(UUID)
}

@MainActor
final class Workspace: ObservableObject {
    @Published var pane: Pane = .overview
    @Published var query = ""
    /// Applied on Return; filters the app list in 「应用」.
    @Published var confirmedAppQuery = ""
    @Published var source: Channel?
    @Published var sort = AppSort.name
    @Published var appScope = AppScope.all
    @Published var inspector: InspectorItem?
    @Published var confirmUninstall = false
    @Published var confirmUpdateAll = false
    @Published var focusSearch = false
    @Published var developerTab = "常用工具"
    @Published var pendingFormula: ToolInstall?
    @Published var pendingNode: String?
    @Published var pendingUpgradeID: String?
    @Published var discoverQuery = ""
    @Published var discoverCategory: String?
    @Published var focusDiscoverSearch = false
    @Published var pendingDiscoverDownloadID: String?
    @Published var pendingDiscoverCaskID: String?

    func show(_ pane: Pane) {
        if self.pane != pane { inspector = nil }
        self.pane = pane
    }

    /// Right detail column appears only after the user selects an item in the current section.
    var detailMatchesPane: Bool {
        guard let inspector else { return false }
        switch (pane, inspector) {
        case (.apps, .app), (.updates, .app): return true
        case (.discover, .discover): return true
        case (.developer, .tool), (.developer, .node): return true
        case (.journal, .activity), (.overview, .activity): return true
        default: return false
        }
    }

    func clearDetail() {
        inspector = nil
    }

    func confirmAppSearch() {
        confirmedAppQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        show(.apps)
    }

    func clearAppSearch() {
        query = ""
        confirmedAppQuery = ""
    }

    var selectedAppID: String? {
        if case .app(let id) = inspector { return id }
        return nil
    }
}
