import SwiftUI
import AppKit

@MainActor final class Library: ObservableObject {
    let journal = Journal()
    @Published var updatingApp: String?
    @Published var developerTools: DeveloperTools?
    @Published var apps = [Entry]()
    @Published var updates = [String: String]()
    @Published var memoryMB = [String: Double]()
    @Published var busy: String?
    @Published var status = "准备扫描"
    @Published var failure: String?
    @Published var checked = false
    @Published var extraFolders: [String]
    @Published var refreshOnLaunch: Bool
    @Published var refreshSchedule: RefreshSchedule
    @Published var availableAppRelease: AppRelease?
    @Published var showSelfUpdateConfirm = false
    @Published var appUpdateStatus = "尚未检查 Argus 更新"
    @Published var checkingAppUpdate = false
    @Published var downloadingAppUpdate = false
    @Published var recommendations = [MacAppRecommendation]()
    @Published var discoverBusy = false
    @Published var discoverStatus = "打开推荐后会读取 GitHub 热门 Mac 软件"

    private let defaults: UserDefaults

    var brewInstalled: Bool { Inventory.brew != nil }
    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    var pendingUpdates: [Entry] {
        apps.filter { app in
            updatingApp == app.id || app.token.flatMap { updates[$0] } != nil
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        extraFolders = defaults.stringArray(forKey: "extraFolders") ?? []
        refreshOnLaunch = defaults.bool(forKey: "refreshOnLaunch")
        refreshSchedule = RefreshSchedule.load(from: defaults)
    }

    func setRefreshOnLaunch(_ value: Bool) {
        refreshOnLaunch = value
        defaults.set(value, forKey: "refreshOnLaunch")
    }

    func setRefreshSchedule(_ value: RefreshSchedule) {
        refreshSchedule = value
        RefreshSchedule.save(value, defaults: defaults)
    }

    func memoryLabel(for app: Entry) -> String {
        MemoryFootprint.format(memoryMB[app.id])
    }

    func reload(refresh: Bool = false) async {
        guard busy == nil else { return }
        busy = "正在扫描应用"
        defer { busy = nil }
        let id = journal.begin(refresh ? "检查应用更新" : "扫描应用")
        await scan()
        refreshMemory()
        journal.append("扫描到 " + String(apps.count) + " 个应用。\n", to: id)
        let issue = await check(refresh: refresh, output: journal.reporter(for: id))
        journal.finish(id, issue == nil ? .done : .failed, issue ?? status)
    }

    private func scan() async {
        let folders = extraFolders
        apps = await Task.detached { Inventory.scan(extra: folders) }.value
    }

    func refreshMemory() {
        let paths = apps.map(\.id)
        Task.detached(priority: .utility) {
            var map = [String: Double]()
            for path in paths {
                if let mb = MemoryFootprint.residentMegabytes(forAppPath: path) {
                    map[path] = (mb * 10).rounded() / 10
                }
            }
            let snapshot = map
            await MainActor.run { self.memoryMB = snapshot }
        }
    }

    func refreshMemory(forAppPath path: String) {
        Task.detached(priority: .utility) {
            guard let mb = MemoryFootprint.residentMegabytes(forAppPath: path) else { return }
            let rounded = (mb * 10).rounded() / 10
            await MainActor.run {
                self.memoryMB[path] = rounded
            }
        }
    }

    @discardableResult private func check(refresh: Bool, output: ((String) -> Void)? = nil) async -> String? {
        updates = [:]
        checked = false
        guard let brew = Inventory.brew else { status = "未检测到 Homebrew"; return refresh ? status : nil }
        busy = refresh ? "正在刷新 Homebrew 目录" : "正在读取本地更新目录"
        do {
            updates = try await Task.detached { try Updates.check(brew, refresh: refresh, output: output) }.value
            checked = true
            status = (refresh ? "更新检查完成" : "已读取本地目录") + " · " + Date().formatted(date: .omitted, time: .shortened)
        } catch {
            status = "更新检查失败"
            failure = error.localizedDescription
            return error.localizedDescription
        }
        return nil
    }

    func checkAppReleaseIfNeeded() async {
        let now = Date()
        let last = defaults.object(forKey: AppVersionCheck.lastCheckKey) as? Date
        guard AppVersionCheck.shouldCheck(now: now, last: last) else { return }
        await refreshAppRelease(force: false)
    }

    func checkAppUpdateNow() async {
        await refreshAppRelease(force: true)
    }

    func refreshAppRelease(force: Bool = false) async {
        guard !checkingAppUpdate else { return }
        checkingAppUpdate = true
        appUpdateStatus = "正在检查 Argus 更新"
        defer { checkingAppUpdate = false }
        do {
            let release = try await AppVersionCheck.fetchLatest()
            defaults.set(Date(), forKey: AppVersionCheck.lastCheckKey)
            if AppVersionCheck.isNewer(candidate: release.version, than: currentVersion) {
                if !force, AppVersionCheck.dismissedVersion(defaults: defaults) == release.version {
                    availableAppRelease = nil
                    appUpdateStatus = "已忽略 \(release.version)"
                } else {
                    availableAppRelease = release
                    appUpdateStatus = "发现新版本 \(release.version)"
                }
            } else {
                availableAppRelease = nil
                appUpdateStatus = "已是最新版本 \(currentVersion)"
            }
        } catch {
            appUpdateStatus = error.localizedDescription
            if force { failure = error.localizedDescription }
        }
    }

    func dismissAppRelease() {
        if let version = availableAppRelease?.version {
            AppVersionCheck.dismiss(version, defaults: defaults)
        }
        availableAppRelease = nil
        appUpdateStatus = "已忽略此版本"
    }

    func beginSelfUpdateFlow() {
        showSelfUpdateConfirm = true
    }

    func openSelfUpdateInstructions() {
        showSelfUpdateConfirm = false
        if let url = availableAppRelease?.url, !url.isEmpty, let link = URL(string: url) {
            NSWorkspace.shared.open(link)
            return
        }
        status = "请打开发布页下载新版本，然后替换 Argus.app。"
    }

    func downloadAppUpdate() async {
        showSelfUpdateConfirm = false
        guard let release = availableAppRelease else { return }
        guard let link = release.downloadURL, let remote = URL(string: link), let name = release.downloadName else {
            openSelfUpdateInstructions()
            return
        }
        guard !downloadingAppUpdate else { return }
        downloadingAppUpdate = true
        appUpdateStatus = "正在下载 \(name)"
        let journalID = journal.begin("下载 Argus " + release.version)
        defer { downloadingAppUpdate = false }
        do {
            let file = try await GitHubDiscover.download(remote, named: name)
            journal.finish(journalID, .done, file.path)
            reveal(file)
            status = name + " 已下载。解压后替换 Argus.app，再重新打开。"
            appUpdateStatus = "已下载 \(name)，请替换后重新打开"
        } catch {
            journal.finish(journalID, .failed, error.localizedDescription)
            failure = error.localizedDescription
            appUpdateStatus = error.localizedDescription
        }
    }

    func upgrade(_ app: Entry) async {
        guard busy == nil, let token = app.token, updates[token] != nil, let brew = Inventory.brew else { return }
        busy = "正在更新 " + app.name
        updatingApp = app.id
        let id = journal.begin("更新 " + app.name)
        let report = journal.reporter(for: id)
        journal.append(app.version + " → " + (updates[token] ?? "") + "\n", to: id)
        defer { busy = nil; updatingApp = nil }
        do {
            _ = try await Task.detached { try Updates.run(brew, ["upgrade", "--cask", "--greedy-auto-updates", token], output: report) }.value
        } catch {
            let errorText = error.localizedDescription
            await scan()
            await check(refresh: false)
            refreshMemory()
            status = app.name + " 更新失败"
            failure = errorText
            journal.finish(id, .failed, errorText)
            return
        }
        await scan()
        await check(refresh: false)
        refreshMemory()
        if checked && updates[token] == nil {
            status = app.name + " 已更新"
            journal.finish(id, .done, status)
        } else {
            journal.finish(id, .interrupted, checked ? "Homebrew 仍列出可用更新。" : status)
        }
    }

    func upgradeAll() async {
        let targets = pendingUpdates.filter { $0.token.flatMap { updates[$0] } != nil }
        guard !targets.isEmpty else { return }
        for app in targets {
            await upgrade(app)
            if failure != nil { break }
        }
    }

    func uninstall(_ app: Entry) async {
        guard busy == nil else { return }
        let id = journal.begin("卸载 " + app.name)
        let report = journal.reporter(for: id)
        busy = "正在卸载 " + app.name
        defer { busy = nil }
        let folders = extraFolders
        do {
            try await Task.detached {
                try Uninstall.perform(app, inventory: Inventory.scan(extra: folders), output: report)
            }.value
            status = app.name + (app.channel == .brew ? " 已卸载" : " 已移到废纸篓")
            journal.finish(id, .done, status)
            if let token = app.token { updates.removeValue(forKey: token) }
        } catch {
            journal.finish(id, .failed, error.localizedDescription)
            status = app.name + " 卸载失败"
            failure = error.localizedDescription
        }
        await scan()
        refreshMemory()
    }

    func loadDevelopers() async {
        guard busy == nil else { return }
        busy = "正在识别开发环境"
        defer { busy = nil }
        developerTools = await Task.detached { DeveloperTools.scan() }.value
        status = "已刷新开发环境"
    }

    func changeDeveloper(_ title: String, perform: @escaping (@escaping (String) -> Void) throws -> Void) async {
        guard busy == nil else { return }
        let id = journal.begin(title)
        busy = title
        let report = journal.reporter(for: id)
        defer { busy = nil }
        do {
            try await Task.detached { try perform(report) }.value
            status = title + " · 已完成"
            journal.finish(id, .done, status)
        } catch {
            status = title + " · 失败"
            failure = error.localizedDescription
            journal.finish(id, .failed, error.localizedDescription)
        }
        developerTools = await Task.detached { DeveloperTools.scan() }.value
    }

    func manageFormula(_ item: ToolInstall) async {
        guard let brew = Inventory.brew, let formula = item.formula else { return }
        let command = item.path == nil ? "install" : "upgrade"
        await changeDeveloper((item.path == nil ? "安装 " : "升级 ") + formula) { report in
            report("正在刷新 Homebrew 目录…\n")
            _ = try Updates.run(brew, ["update"], output: report)
            _ = try Updates.run(brew, [command, "--formula", formula], output: report)
        }
    }

    func folder() async {
        guard busy == nil else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "加入应用库"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        await addFolder(url.path)
    }

    func addFolder(_ path: String) async {
        extraFolders = ShelfFolders.add(path, to: extraFolders)
        defaults.set(extraFolders, forKey: "extraFolders")
        await reload()
    }

    func removeFolder(_ path: String) async {
        extraFolders = ShelfFolders.remove(path, from: extraFolders)
        defaults.set(extraFolders, forKey: "extraFolders")
        await reload()
    }

    func copy(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        status = "已拷贝" + label
    }

    func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func quit(app: Entry) {
        guard let running = RunningApps.runningApplication(matchingAppPath: app.id) else { return }
        _ = running.terminate()
    }

    func open(_ url: URL) {
        if !NSWorkspace.shared.open(url) { failure = "无法打开 " + url.absoluteString }
    }

    func loadDiscover(force: Bool = false) async {
        guard !discoverBusy else { return }
        if recommendations.isEmpty {
            if let cached = DiscoverCache.load() {
                recommendations = cached
                discoverStatus = "已显示缓存的 GitHub 推荐"
                if !force { return }
            } else {
                recommendations = DiscoverCatalog.apps
            }
        } else if !force, recommendations.contains(where: { $0.stars > 0 }) {
            return
        }
        discoverBusy = true
        discoverStatus = "正在读取 GitHub 热门仓库"
        defer { discoverBusy = false }
        do {
            let remotes = try await GitHubDiscover.searchPopularMacApps()
            recommendations = DiscoverMerge.apply(catalog: DiscoverCatalog.apps, remotes: remotes)
            DiscoverCache.save(recommendations)
            discoverStatus = "已按 GitHub 星标更新 · " + Date().formatted(date: .omitted, time: .shortened)
        } catch {
            if recommendations.isEmpty { recommendations = DiscoverCatalog.apps }
            discoverStatus = error.localizedDescription
            failure = error.localizedDescription
        }
    }

    func refreshDiscoverRelease(_ id: String) async {
        guard let index = recommendations.firstIndex(where: { $0.id == id }) else { return }
        let repo = recommendations[index].repo
        do {
            let release = try await GitHubDiscover.latestRelease(repo: repo)
            recommendations[index] = DiscoverMerge.apply(release: release, to: recommendations[index])
        } catch let error as DiscoverError {
            var next = recommendations[index]
            if case .http(404) = error {
                next.latestTag = "无发布版本"
            } else if case .rateLimited = error {
                next.latestTag = "暂时无法读取"
            } else {
                next.latestTag = "读取失败"
            }
            recommendations[index] = next
            discoverStatus = error.localizedDescription
        } catch {
            var next = recommendations[index]
            next.latestTag = "读取失败"
            recommendations[index] = next
            discoverStatus = error.localizedDescription
        }
    }

    func downloadRecommendation(_ item: MacAppRecommendation) async {
        guard !discoverBusy else { return }
        discoverBusy = true
        let journalID = journal.begin("下载 " + item.name)
        defer { discoverBusy = false }
        do {
            var current = recommendations.first(where: { $0.id == item.id }) ?? item
            if current.downloadURL == nil {
                discoverStatus = "正在查找 " + item.name + " 的安装包"
                let release = try await GitHubDiscover.latestRelease(repo: current.repo)
                current = DiscoverMerge.apply(release: release, to: current)
                if let index = recommendations.firstIndex(where: { $0.id == current.id }) {
                    recommendations[index] = current
                }
            }
            guard let link = current.downloadURL, let remote = URL(string: link), let name = current.downloadName else {
                if let page = current.releasesURL { open(page) }
                throw DiscoverError.missingAsset
            }
            discoverStatus = "正在下载 " + name
            journal.append(link + "\n", to: journalID)
            let file = try await GitHubDiscover.download(remote, named: name)
            status = item.name + " 已下载到 " + file.path
            discoverStatus = status
            journal.finish(journalID, .done, file.path)
            reveal(file)
        } catch {
            status = item.name + " 下载失败"
            discoverStatus = error.localizedDescription
            failure = error.localizedDescription
            journal.finish(journalID, .failed, error.localizedDescription)
        }
    }

    func installRecommendationCask(_ item: MacAppRecommendation) async {
        guard let brew = Inventory.brew, let cask = item.cask else { return }
        await changeDeveloper("安装 " + item.name) { report in
            report("正在刷新 Homebrew 目录…\n")
            _ = try Updates.run(brew, ["update"], output: report)
            _ = try Updates.run(brew, ["install", "--cask", cask], output: report)
        }
        await scan()
        refreshMemory()
    }
}