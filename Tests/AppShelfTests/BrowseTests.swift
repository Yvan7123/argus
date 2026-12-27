import Foundation
import Testing
@testable import AppShelf

struct BrowseTests {
    private func app(_ name: String, version: String, channel: Channel, path: String, token: String? = nil) -> Entry {
        Entry(url: URL(fileURLWithPath: path), name: name, identifier: name.lowercased(), version: version, channel: channel, token: token, fileID: nil)
    }

    @Test func filtersByQuerySourceAndUpdates() {
        let apps = [
            app("Alpha", version: "1.0", channel: .direct, path: "/Applications/Alpha.app"),
            app("Beta", version: "2.4", channel: .brew, path: "/Applications/Beta.app", token: "beta"),
            app("Gamma", version: "3.0", channel: .store, path: "/Applications/Gamma.app")
        ]
        let updates = ["beta": "2.5"]
        #expect(Browse.visible(apps, query: "alp", source: nil, updates: updates, updatingID: nil, onlyUpdates: false).map(\.name) == ["Alpha"])
        #expect(Browse.visible(apps, query: "", source: .store, updates: updates, updatingID: nil, onlyUpdates: false).map(\.name) == ["Gamma"])
        #expect(Browse.visible(apps, query: "", source: nil, updates: updates, updatingID: nil, onlyUpdates: true).map(\.name) == ["Beta"])
        #expect(Browse.visible(apps, query: "2.4", source: nil, updates: updates, updatingID: nil, onlyUpdates: false).map(\.name) == ["Beta"])
        #expect(Browse.visible(apps, query: "", source: nil, updates: updates, updatingID: nil, onlyUpdates: true).map(\.name) == ["Beta"])
        #expect(Browse.visible(apps, query: "", source: nil, updates: updates, updatingID: nil, onlyUpdates: false, onlyRunning: true, runningPaths: ["/Applications/Gamma.app"]).map(\.name) == ["Gamma"])
    }

    @Test func sortsByNameVersionAndSource() {
        let apps = [
            app("Beta", version: "2.0", channel: .store, path: "/b"),
            app("Alpha", version: "10.0", channel: .brew, path: "/a"),
            app("Gamma", version: "3.0", channel: .direct, path: "/g")
        ]
        #expect(Browse.sorted(apps, by: .name).map(\.name) == ["Alpha", "Beta", "Gamma"])
        #expect(Browse.sorted(apps, by: .version).map(\.name) == ["Alpha", "Gamma", "Beta"])
        #expect(Browse.sorted(apps, by: .source).map(\.channel) == [.brew, .store, .direct])
    }

    @Test func addsAndRemovesScanFoldersWithoutDuplicates() {
        #expect(ShelfFolders.add("/tmp/apps", to: []) == ["/tmp/apps"])
        #expect(ShelfFolders.add("/tmp/apps", to: ["/tmp/apps"]) == ["/tmp/apps"])
        #expect(ShelfFolders.add("  ", to: ["/tmp/apps"]) == ["/tmp/apps"])
        #expect(ShelfFolders.remove("/tmp/apps", from: ["/tmp/apps", "/opt/apps"]) == ["/opt/apps"])
    }

    @Test func recognizesInProgressUpdateTitles() {
        #expect(InProgressUpdate.matches(title: "更新 LocalSend"))
        #expect(InProgressUpdate.matches(title: "升级 openjdk"))
        #expect(InProgressUpdate.matches(title: "安装 jq"))
        #expect(!InProgressUpdate.matches(title: "扫描应用"))
        #expect(!InProgressUpdate.matches(title: "检查应用更新"))
        #expect(!InProgressUpdate.matches(title: "卸载 Safari"))
        #expect(!InProgressUpdate.matches(title: "切换 Node 默认版本至 v20"))
    }

    @Test func matchesDeveloperToolsByNamePathOrFormula() {
        let tool = ToolInstall(name: "Python", version: "3.13.2", path: "/opt/homebrew/bin/python3", source: "Homebrew", formula: "python@3.13")
        #expect(Browse.matches(tool, query: "python"))
        #expect(Browse.matches(tool, query: "3.13"))
        #expect(Browse.matches(tool, query: "homebrew"))
        #expect(!Browse.matches(tool, query: "rust"))
    }
}
