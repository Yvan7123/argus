import Foundation

enum MachineArch: String {
    case arm64, x86_64, unknown

    static var current: MachineArch {
        #if arch(arm64)
        return .arm64
        #elseif arch(x86_64)
        return .x86_64
        #else
        return .unknown
        #endif
    }
}

struct ReleaseAsset: Codable, Hashable {
    let name: String
    let size: Int
    let downloadURL: String

    enum CodingKeys: String, CodingKey {
        case name, size
        case downloadURL = "browser_download_url"
    }
}

struct GitHubRelease: Codable, Hashable {
    let tag: String
    let pageURL: String
    let assets: [ReleaseAsset]
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case tag = "tag_name"
        case pageURL = "html_url"
        case assets
        case notes = "body"
    }
}

struct RemoteRepo: Codable, Hashable {
    let name: String
    let fullName: String
    let htmlURL: String
    let description: String?
    let stars: Int
    let language: String?
    let archived: Bool
    let fork: Bool
    let topics: [String]
    let homepage: String?

    enum CodingKeys: String, CodingKey {
        case name, description, language, archived, fork, topics, homepage
        case fullName = "full_name"
        case htmlURL = "html_url"
        case stars = "stargazers_count"
    }

    init(name: String, fullName: String, htmlURL: String, description: String?, stars: Int, language: String?, archived: Bool, fork: Bool, topics: [String], homepage: String?) {
        self.name = name
        self.fullName = fullName
        self.htmlURL = htmlURL
        self.description = description
        self.stars = stars
        self.language = language
        self.archived = archived
        self.fork = fork
        self.topics = topics
        self.homepage = homepage
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        fullName = try container.decode(String.self, forKey: .fullName)
        htmlURL = try container.decode(String.self, forKey: .htmlURL)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        stars = try container.decode(Int.self, forKey: .stars)
        language = try container.decodeIfPresent(String.self, forKey: .language)
        archived = try container.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        fork = try container.decodeIfPresent(Bool.self, forKey: .fork) ?? false
        topics = try container.decodeIfPresent([String].self, forKey: .topics) ?? []
        homepage = try container.decodeIfPresent(String.self, forKey: .homepage)
    }
}

struct GitHubSearchResponse: Codable {
    let items: [RemoteRepo]
}

struct MacAppRecommendation: Identifiable, Hashable, Codable {
    var id: String { repo.lowercased() }
    var name: String
    var repo: String
    var summary: String
    var category: String
    var stars: Int
    var language: String
    var homepage: String
    var htmlURL: String
    var cask: String?
    var latestTag: String?
    var releasePage: String?
    var downloadName: String?
    var downloadURL: String?
    var downloadSize: Int?

    var githubURL: URL? { URL(string: htmlURL) }
    var homepageURL: URL? {
        let trimmed = homepage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }
    var releasesURL: URL? {
        if let releasePage, let url = URL(string: releasePage) { return url }
        return URL(string: htmlURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/releases")
    }
}

enum DiscoverCatalog {
    static let githubHot = "GitHub 热门"

    static let apps: [MacAppRecommendation] = [
        item("IINA", "iina/iina", "现代的 macOS 视频播放器。", "影音", "iina"),
        item("Ghostty", "ghostty-org/ghostty", "原生、快速的终端。", "终端", "ghostty"),
        item("UTM", "utmapp/UTM", "在 Mac 上运行虚拟机。", "虚拟机", "utm"),
        item("Stats", "exelban/stats", "在菜单栏查看系统状态。", "菜单栏", "stats"),
        item("MonitorControl", "MonitorControl/MonitorControl", "用键盘调节外接显示器亮度和音量。", "菜单栏", "monitorcontrol"),
        item("Rectangle", "rxhanson/Rectangle", "用快捷键整理窗口。", "窗口", "rectangle"),
        item("Ice", "jordanbaird/Ice", "隐藏和整理菜单栏图标。", "菜单栏", "jordanbaird-ice"),
        item("AeroSpace", "nikitabobko/AeroSpace", "平铺式窗口管理。", "窗口", "aerospace"),
        item("CodeEdit", "CodeEditApp/CodeEdit", "原生 macOS 代码编辑器。", "开发", "codeedit"),
        item("Karabiner-Elements", "pqrs-org/Karabiner-Elements", "键盘改键工具。", "输入", "karabiner-elements"),
        item("Maccy", "p0deje/Maccy", "轻量剪贴板历史。", "效率", "maccy"),
        item("Mos", "Caldis/Mos", "让鼠标滚轮更顺滑。", "输入", "mos"),
        item("AltTab", "lwouis/alt-tab-macos", "用 Windows 风格切换窗口。", "窗口", "alt-tab"),
        item("Amethyst", "ianyh/Amethyst", "自动平铺窗口管理器。", "窗口", "amethyst"),
        item("LocalSend", "localsend/localsend", "在局域网设备间互传文件。", "工具", "localsend"),
        item("Zed", "zed-industries/zed", "高性能代码编辑器。", "开发", "zed"),
        item("Alacritty", "alacritty/alacritty", "GPU 加速终端。", "终端", "alacritty"),
        item("WezTerm", "wezterm/wezterm", "跨平台 GPU 终端。", "终端", "wezterm"),
        item("iTerm2", "iterm2/iTerm2", "常用的 macOS 终端。", "终端", "iterm2"),
        item("kitty", "kovidgoyal/kitty", "快速、可扩展的终端。", "终端", "kitty"),
        item("GitHub Desktop", "desktop/desktop", "图形化 Git 客户端。", "开发", "github"),
        item("OBS Studio", "obsproject/obs-studio", "录屏和直播。", "影音", "obs"),
        item("HandBrake", "HandBrake/HandBrake", "视频转码。", "影音", "handbrake"),
        item("OpenEmu", "OpenEmu/OpenEmu", "复古游戏模拟器。", "工具", "openemu"),
        item("Hammerspoon", "Hammerspoon/hammerspoon", "用 Lua 自动化 macOS。", "效率", "hammerspoon"),
        item("LinearMouse", "linearmouse/linearmouse", "自定义鼠标和触控板。", "输入", "linearmouse"),
        item("Gifski", "sindresorhus/Gifski", "把视频转成高质量 GIF。", "工具", "gifski"),
        item("Joplin", "laurent22/joplin", "开源笔记应用。", "写作", "joplin"),
        item("AppFlowy", "AppFlowy-IO/AppFlowy", "开源笔记与文档。", "写作", "appflowy"),
        item("Visual Studio Code", "microsoft/vscode", "常用代码编辑器。", "开发", "visual-studio-code"),
        item("Tabby", "Eugeny/tabby", "可高度配置的终端。", "终端", "tabby"),
        item("Transmission", "transmission/transmission", "BitTorrent 客户端。", "工具", "transmission"),
        item("KeePassXC", "keepassxreboot/keepassxc", "本地密码管理。", "工具", "keepassxc"),
        item("Rancher Desktop", "rancher-sandbox/rancher-desktop", "在 Mac 上运行容器。", "开发", "rancher"),
        item("PlayCover", "PlayCover/PlayCover", "在 Apple 芯片 Mac 上运行 iOS 应用。", "工具", nil),
        item("MacDown", "MacDownApp/macdown", "Markdown 编辑器。", "写作", "macdown"),
        item("VimR", "qvacua/vimr", "带图形界面的 Neovim。", "开发", "vimr"),
        item("Hidden Bar", "dwarvesf/hidden", "隐藏菜单栏图标。", "菜单栏", "hiddenbar")
    ]

    static let catalogIDs: Set<String> = Set(apps.map { $0.id })

    static func item(_ name: String, _ repo: String, _ summary: String, _ category: String, _ cask: String?) -> MacAppRecommendation {
        MacAppRecommendation(
            name: name,
            repo: repo,
            summary: summary,
            category: category,
            stars: 0,
            language: "",
            homepage: "",
            htmlURL: "https://github.com/" + repo,
            cask: cask
        )
    }
}

enum MacAssetPicker {
    static func pick(_ assets: [ReleaseAsset], arch: MachineArch = .current) -> ReleaseAsset? {
        assets
            .compactMap { asset -> (ReleaseAsset, Int)? in
                guard let score = score(asset.name, arch: arch) else { return nil }
                return (asset, score)
            }
            .max { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
                return lhs.0.size < rhs.0.size
            }?
            .0
    }

    static func score(_ name: String, arch: MachineArch) -> Int? {
        let lower = name.lowercased()
        if isRejected(lower) { return nil }
        var value = 0
        if lower.hasSuffix(".dmg") { value += 100 }
        else if lower.hasSuffix(".pkg") { value += 80 }
        else if lower.hasSuffix(".zip") { value += 50 }
        else { return nil }

        if containsAny(lower, ["mac", "darwin", "osx", "macos"]) { value += 20 }
        if lower.contains("universal") { value += 18 }

        let arm = containsAny(lower, ["arm64", "aarch64", "apple-silicon", "applesilicon"])
        let intel = containsAny(lower, ["x86_64", "x64", "amd64", "intel"])
        switch arch {
        case .arm64:
            if arm { value += 12 }
            if intel && !arm && !lower.contains("universal") { value -= 30 }
        case .x86_64:
            if intel { value += 12 }
            if arm && !intel && !lower.contains("universal") { value -= 30 }
        case .unknown:
            break
        }
        return value
    }

    private static func isRejected(_ name: String) -> Bool {
        if name.contains("source code") { return true }
        return containsAny(name, [
            ".exe", ".msi", ".apk", ".appimage", ".deb", ".rpm", ".snap",
            "windows", "linux", "android", "win32", "win64", ".sha256", ".sig", ".blockmap"
        ])
    }

    private static func containsAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.contains($0) }
    }
}

enum DiscoverFilter {
    static func isLikelyMacApp(_ repo: RemoteRepo) -> Bool {
        if repo.archived || repo.fork { return false }
        let blob = ([repo.name, repo.description ?? ""] + repo.topics).joined(separator: " ").lowercased()
        if blob.contains("awesome") || blob.contains("curated list") || blob.contains("interview") { return false }
        if DiscoverCatalog.catalogIDs.contains(repo.fullName.lowercased()) { return true }
        let topics = Set(repo.topics.map { $0.lowercased() })
        return topics.contains("macos-app") || topics.contains("mac-app")
    }

    static func visible(_ items: [MacAppRecommendation], query: String, category: String?) -> [MacAppRecommendation] {
        items.filter { item in
            if let category, item.category != category { return false }
            return Browse.matches([item.name, item.repo, item.summary, item.category, item.language], query: query)
        }
        .sorted { lhs, rhs in
            if lhs.stars != rhs.stars { return lhs.stars > rhs.stars }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    static func installedMatch(_ item: MacAppRecommendation, apps: [Entry]) -> Entry? {
        let keys = normalizedKeys(for: item)
        return apps.first { app in
            let names = [app.name, URL(fileURLWithPath: app.id).deletingPathExtension().lastPathComponent]
            return names.contains { keys.contains(normalize($0)) }
        }
    }

    static func categories(in items: [MacAppRecommendation]) -> [String] {
        Array(Set(items.map(\.category))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private static func normalizedKeys(for item: MacAppRecommendation) -> Set<String> {
        var keys: Set<String> = [normalize(item.name), normalize(item.repo.split(separator: "/").last.map(String.init) ?? item.repo)]
        if let cask = item.cask { keys.insert(normalize(cask.replacingOccurrences(of: "-", with: " "))) }
        return keys.filter { !$0.isEmpty }
    }

    static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: ".app", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")
    }
}

enum DiscoverMerge {
    static func apply(catalog: [MacAppRecommendation], remotes: [RemoteRepo]) -> [MacAppRecommendation] {
        var byID = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        for remote in remotes where DiscoverFilter.isLikelyMacApp(remote) {
            let key = remote.fullName.lowercased()
            if var existing = byID[key] {
                existing.stars = remote.stars
                existing.language = remote.language ?? existing.language
                if let description = remote.description, !description.isEmpty { existing.summary = description }
                existing.htmlURL = remote.htmlURL
                if let homepage = remote.homepage, !homepage.isEmpty { existing.homepage = homepage }
                byID[key] = existing
            } else {
                byID[key] = MacAppRecommendation(
                    name: remote.name,
                    repo: remote.fullName,
                    summary: remote.description ?? "GitHub 上较受关注的 macOS 项目。",
                    category: DiscoverCatalog.githubHot,
                    stars: remote.stars,
                    language: remote.language ?? "",
                    homepage: remote.homepage ?? "",
                    htmlURL: remote.htmlURL,
                    cask: nil
                )
            }
        }
        return Array(byID.values)
    }

    static func apply(release: GitHubRelease, to item: MacAppRecommendation, arch: MachineArch = .current) -> MacAppRecommendation {
        var next = item
        next.latestTag = release.tag
        next.releasePage = release.pageURL
        if let asset = MacAssetPicker.pick(release.assets, arch: arch) {
            next.downloadName = asset.name
            next.downloadURL = asset.downloadURL
            next.downloadSize = asset.size
        } else {
            next.downloadName = nil
            next.downloadURL = nil
            next.downloadSize = nil
        }
        return next
    }
}

enum DiscoverCache {
    static let maxAge: TimeInterval = 6 * 3600

    struct Snapshot: Codable {
        var savedAt: Date
        var items: [MacAppRecommendation]
    }

    static func fileURL(fileManager: FileManager = .default) -> URL {
        let root = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return root.appendingPathComponent("Argus/discover-cache.json")
    }

    static func load(now: Date = Date(), fileManager: FileManager = .default) -> [MacAppRecommendation]? {
        let url = fileURL(fileManager: fileManager)
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              now.timeIntervalSince(snapshot.savedAt) < maxAge,
              !snapshot.items.isEmpty else { return nil }
        return snapshot.items
    }

    static func save(_ items: [MacAppRecommendation], now: Date = Date(), fileManager: FileManager = .default) {
        let url = fileURL(fileManager: fileManager)
        try? fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let snapshot = Snapshot(savedAt: now, items: items)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

enum GitHubDiscover {
    static let searchQueries = [
        "topic:macos-app stars:>2000 archived:false fork:false",
        "topic:mac-app stars:>2000 archived:false fork:false"
    ]

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.httpAdditionalHeaders = [
            "Accept": "application/vnd.github+json",
            "User-Agent": "Argus",
            "X-GitHub-Api-Version": "2022-11-28"
        ]
        return URLSession(configuration: config)
    }

    static func searchPopularMacApps(session: URLSession = session()) async throws -> [RemoteRepo] {
        var repos = [RemoteRepo]()
        var seen = Set<String>()
        for query in searchQueries {
            var components = URLComponents(string: "https://api.github.com/search/repositories")!
            components.queryItems = [
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "sort", value: "stars"),
                URLQueryItem(name: "order", value: "desc"),
                URLQueryItem(name: "per_page", value: "30")
            ]
            let decoded: GitHubSearchResponse = try await get(components.url!, session: session)
            for item in decoded.items where seen.insert(item.fullName.lowercased()).inserted {
                repos.append(item)
            }
        }
        return repos
    }

    static func latestRelease(repo: String, session: URLSession = session()) async throws -> GitHubRelease {
        let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
        return try await get(url, session: session)
    }

    static func download(_ remote: URL, named: String, session: URLSession = session()) async throws -> URL {
        let (temp, response) = try await session.download(from: remote)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw DiscoverError.http(http.statusCode)
        }
        let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = uniqueURL(in: folder, named: named)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: temp, to: destination)
        return destination
    }

    static func uniqueURL(in folder: URL, named: String) -> URL {
        let base = folder.appendingPathComponent(named)
        if !FileManager.default.fileExists(atPath: base.path) { return base }
        let stem = base.deletingPathExtension().lastPathComponent
        let ext = base.pathExtension
        for index in 2...99 {
            let candidate = ext.isEmpty
                ? folder.appendingPathComponent("\(stem)-\(index)")
                : folder.appendingPathComponent("\(stem)-\(index).\(ext)")
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
        }
        return folder.appendingPathComponent(UUID().uuidString + "-" + named)
    }

    private static func get<T: Decodable>(_ url: URL, session: URLSession) async throws -> T {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw DiscoverError.badResponse }
        if http.statusCode == 403 || http.statusCode == 429 {
            throw DiscoverError.rateLimited
        }
        guard (200...299).contains(http.statusCode) else { throw DiscoverError.http(http.statusCode) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw DiscoverError.decode
        }
    }
}

enum DiscoverError: LocalizedError {
    case badResponse, rateLimited, decode, http(Int), missingAsset

    var errorDescription: String? {
        switch self {
        case .badResponse: return "GitHub 返回了无法识别的响应。"
        case .rateLimited: return "GitHub 请求次数已达上限，请稍后再刷新。"
        case .decode: return "无法解析 GitHub 返回的数据。"
        case .http(let code): return "GitHub 请求失败（\(code)）。"
        case .missingAsset: return "这个版本没有可直接下载的 Mac 安装包。"
        }
    }
}

enum DiscoverFormat {
    static func stars(_ value: Int) -> String {
        if value <= 0 { return "—" }
        if value >= 1000 {
            let thousands = Double(value) / 1000
            return String(format: thousands >= 10 ? "%.0fk" : "%.1fk", thousands)
        }
        return "\(value)"
    }

    static func size(_ bytes: Int?) -> String {
        guard let bytes, bytes > 0 else { return "—" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }

    static func latestVersion(_ tag: String?) -> String {
        tag ?? "读取中"
    }

    static func isReleaseTag(_ tag: String?) -> Bool {
        guard let tag, !tag.isEmpty else { return false }
        return !["无发布版本", "暂时无法读取", "读取失败", "读取中"].contains(tag)
    }
}
