import Foundation

enum RefreshSchedule: String, CaseIterable, Identifiable {
    case manual = "手动"
    case sixHours = "每 6 小时"
    case daily = "每 24 小时"
    var id: String { rawValue }
    var interval: TimeInterval? {
        switch self {
        case .manual: return nil
        case .sixHours: return 6 * 3600
        case .daily: return 24 * 3600
        }
    }
    static func load(from defaults: UserDefaults = .standard) -> RefreshSchedule {
        RefreshSchedule(rawValue: defaults.string(forKey: "refreshSchedule") ?? "") ?? .manual
    }
    static func save(_ value: RefreshSchedule, defaults: UserDefaults = .standard) {
        defaults.set(value.rawValue, forKey: "refreshSchedule")
    }
}

struct AppRelease: Codable, Equatable {
    let version: String
    let notes: String
    let url: String?
    var downloadURL: String? = nil
    var downloadName: String? = nil
}

enum AppVersionCheck {
    static let repo = "Yvan7123/argus"
    static let dismissKey = "dismissedAppReleaseVersion"
    static let lastCheckKey = "lastAppReleaseCheck"
    static let checkInterval: TimeInterval = 4 * 3600

    static func normalizedVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("v") { return String(trimmed.dropFirst()) }
        return trimmed
    }

    static func release(from github: GitHubRelease) -> AppRelease {
        let zip = github.assets.first {
            let name = $0.name.lowercased()
            return name.hasSuffix(".zip") && name.contains("argus")
        } ?? github.assets.first { $0.name.lowercased().hasSuffix(".zip") }
        let notes = github.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return AppRelease(
            version: normalizedVersion(github.tag),
            notes: notes.isEmpty ? "GitHub 上有新的 Argus 版本。" : notes,
            url: github.pageURL,
            downloadURL: zip?.downloadURL,
            downloadName: zip?.name
        )
    }

    static func fetchLatest(session: URLSession = GitHubDiscover.session()) async throws -> AppRelease {
        release(from: try await GitHubDiscover.latestRelease(repo: repo, session: session))
    }

    static func isNewer(candidate: String, than current: String) -> Bool {
        compare(candidate, current) == .orderedDescending
    }

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = normalizedVersion(lhs).split(separator: ".").map { Int($0) ?? 0 }
        let right = normalizedVersion(rhs).split(separator: ".").map { Int($0) ?? 0 }
        let count = max(left.count, right.count)
        for i in 0..<count {
            let l = i < left.count ? left[i] : 0
            let r = i < right.count ? right[i] : 0
            if l != r { return l > r ? .orderedDescending : .orderedAscending }
        }
        return .orderedSame
    }

    static func parseRelease(from data: Data) -> AppRelease? {
        try? JSONDecoder().decode(AppRelease.self, from: data)
    }

    static func bundledRelease() -> AppRelease? {
        guard let url = Bundle.main.url(forResource: "app-release", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return parseRelease(from: data)
    }

    static func shouldCheck(now: Date, last: Date?) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= checkInterval
    }

    static func dismissedVersion(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: dismissKey)
    }

    static func dismiss(_ version: String, defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: dismissKey)
    }
}