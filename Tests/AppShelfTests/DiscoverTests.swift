import Foundation
import Testing
@testable import AppShelf

struct DiscoverTests {
    @Test func prefersMacDiskImageOverLinuxArchive() {
        let assets = [
            ReleaseAsset(name: "App-linux-x86_64.zip", size: 10, downloadURL: "https://example.com/linux.zip"),
            ReleaseAsset(name: "App-windows.exe", size: 12, downloadURL: "https://example.com/win.exe"),
            ReleaseAsset(name: "App-macos-universal.dmg", size: 40, downloadURL: "https://example.com/mac.dmg"),
            ReleaseAsset(name: "Source code.zip", size: 8, downloadURL: "https://example.com/src.zip")
        ]
        #expect(MacAssetPicker.pick(assets, arch: .arm64)?.name == "App-macos-universal.dmg")
    }

    @Test func prefersMatchingArchitecture() {
        let assets = [
            ReleaseAsset(name: "Tool-x86_64.dmg", size: 30, downloadURL: "https://example.com/intel.dmg"),
            ReleaseAsset(name: "Tool-arm64.dmg", size: 28, downloadURL: "https://example.com/arm.dmg")
        ]
        #expect(MacAssetPicker.pick(assets, arch: .arm64)?.name == "Tool-arm64.dmg")
        #expect(MacAssetPicker.pick(assets, arch: .x86_64)?.name == "Tool-x86_64.dmg")
    }

    @Test func rejectsAwesomeListsAndKeepsMacApps() throws {
        let list = try decodeRepo(#"{"name":"awesome-mac","full_name":"jaywcjlove/awesome-mac","html_url":"https://github.com/jaywcjlove/awesome-mac","description":"Awesome Mac software list","stargazers_count":120000,"language":null,"archived":false,"fork":false,"topics":["macos","awesome"],"homepage":null}"#)
        let app = try decodeRepo(#"{"name":"iina","full_name":"iina/iina","html_url":"https://github.com/iina/iina","description":"The modern video player for macOS.","stargazers_count":47000,"language":"Swift","archived":false,"fork":false,"topics":["macos","macos-app"],"homepage":"https://iina.io"}"#)
        #expect(DiscoverFilter.isLikelyMacApp(list) == false)
        #expect(DiscoverFilter.isLikelyMacApp(app) == true)
    }

    @Test func mergeUpdatesCatalogStarsAndAddsHotRepos() throws {
        let remote = try decodeRepo(#"{"name":"iina","full_name":"iina/iina","html_url":"https://github.com/iina/iina","description":"The modern video player for macOS.","stargazers_count":47000,"language":"Swift","archived":false,"fork":false,"topics":["macos-app"],"homepage":"https://iina.io"}"#)
        let extra = try decodeRepo(#"{"name":"HotApp","full_name":"example/HotApp","html_url":"https://github.com/example/HotApp","description":"A Mac utility","stargazers_count":9000,"language":"Swift","archived":false,"fork":false,"topics":["mac-app"],"homepage":null}"#)
        let merged = DiscoverMerge.apply(catalog: DiscoverCatalog.apps, remotes: [remote, extra])
        let iina = merged.first { $0.id == "iina/iina" }
        #expect(iina?.stars == 47000)
        #expect(iina?.language == "Swift")
        #expect(merged.contains { $0.id == "example/hotapp" && $0.category == DiscoverCatalog.githubHot })
    }

    @Test func matchesInstalledAppsByNormalizedName() {
        let item = DiscoverCatalog.item("IINA", "iina/iina", "player", "影音", "iina")
        let apps = [
            Entry(url: URL(fileURLWithPath: "/Applications/IINA.app"), name: "IINA", identifier: "com.colliderli.iina", version: "1.3.5", channel: .direct, token: nil, fileID: nil)
        ]
        #expect(DiscoverFilter.installedMatch(item, apps: apps)?.name == "IINA")
        #expect(DiscoverFilter.visible([item], query: "视频", category: "影音").count == 0)
        #expect(DiscoverFilter.visible([item], query: "iina", category: "影音").map(\.name) == ["IINA"])
    }

    @Test func decodesLatestReleaseAndPicksAsset() throws {
        let json = Data(#"{"tag_name":"v1.3.5","html_url":"https://github.com/iina/iina/releases/tag/v1.3.5","assets":[{"name":"IINA.v1.3.5.dmg","browser_download_url":"https://github.com/iina/iina/releases/download/v1.3.5/IINA.v1.3.5.dmg","size":1234}]}"#.utf8)
        let release = try JSONDecoder().decode(GitHubRelease.self, from: json)
        let item = DiscoverMerge.apply(release: release, to: DiscoverCatalog.item("IINA", "iina/iina", "player", "影音", "iina"), arch: .arm64)
        #expect(item.latestTag == "v1.3.5")
        #expect(DiscoverFormat.latestVersion(nil) == "读取中")
        #expect(DiscoverFormat.isReleaseTag("v1.3.5"))
        #expect(!DiscoverFormat.isReleaseTag("暂时无法读取"))
        #expect(!DiscoverFormat.isReleaseTag(nil))
        #expect(item.downloadName == "IINA.v1.3.5.dmg")
        #expect(DiscoverFormat.stars(47000) == "47k")
    }

    private func decodeRepo(_ json: String) throws -> RemoteRepo {
        try JSONDecoder().decode(RemoteRepo.self, from: Data(json.utf8))
    }
}
