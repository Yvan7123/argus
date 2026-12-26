import Foundation

struct ProgressSnapshot: Codable {
    struct Item: Codable, Identifiable {
        let id: String
        let label: String
        let done: Bool
    }
    let title: String
    let items: [Item]
    var finished: Int { items.filter(\.done).count }
    var fraction: Double {
        guard !items.isEmpty else { return 0 }
        return Double(finished) / Double(items.count)
    }
}

enum BlueprintProgressLoader {
    static func blueprintSummary() -> [(String, [String])] {
        let text = loadText(named: "BLUEPRINT", ext: "md") ?? embeddedBlueprint
        return summarizeBlueprint(text)
    }

    static func progressSnapshot() -> ProgressSnapshot? {
        if let data = loadData(named: "progress", ext: "json") {
            return try? JSONDecoder().decode(ProgressSnapshot.self, from: data)
        }
        return nil
    }

    private static func loadText(named: String, ext: String) -> String? {
        guard let url = Bundle.main.url(forResource: named, withExtension: ext),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return text
    }

    private static func loadData(named: String, ext: String) -> Data? {
        guard let url = Bundle.main.url(forResource: named, withExtension: ext) else { return nil }
        return try? Data(contentsOf: url)
    }

    static func summarizeBlueprint(_ markdown: String) -> [(String, [String])] {
        var sections: [(String, [String])] = []
        var currentTitle = ""
        var bullets: [String] = []
        for line in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("## ") {
                if !currentTitle.isEmpty { sections.append((currentTitle, bullets)) }
                currentTitle = String(trimmed.dropFirst(3))
                bullets = []
                continue
            }
            if trimmed.hasPrefix("- **"), let end = trimmed.firstIndex(of: ":") {
                let head = trimmed.dropFirst(2).prefix(upTo: end).replacingOccurrences(of: "**", with: "")
                let tail = trimmed[trimmed.index(after: end)...].trimmingCharacters(in: .whitespaces)
                bullets.append(head + "：" + tail)
            } else if trimmed.hasPrefix("- ") {
                bullets.append(String(trimmed.dropFirst(2)))
            } else if trimmed.hasPrefix("1. ") || trimmed.hasPrefix("2. ") || trimmed.hasPrefix("3. ") {
                if let dot = trimmed.firstIndex(of: ".") {
                    bullets.append(String(trimmed[trimmed.index(after: dot)...]).trimmingCharacters(in: .whitespaces))
                }
            } else if !trimmed.isEmpty, !trimmed.hasPrefix("#"), currentTitle.isEmpty == false, bullets.isEmpty, trimmed.count < 120 {
                bullets.append(trimmed)
            }
        }
        if !currentTitle.isEmpty { sections.append((currentTitle, bullets)) }
        return sections.filter { !$1.isEmpty }
    }

    private static let embeddedBlueprint = """
    # Argus
    ## 主窗口
    - 三栏：导航、内容、检查器
    ## 界面
    - 概览、应用、推荐、更新、开发环境、记录
    """
}