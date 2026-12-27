import Foundation
import Testing
@testable import AppShelf

struct PreferencesTests {
    @Test func productDisplayNameIsArgus() {
        #expect(ProductName.display == "Argus")
        #expect(ProductName.chinese == "Argus")
    }

    private func isolatedDefaults() -> (UserDefaults, String) {
        let name = "local.ambience.tests." + UUID().uuidString
        return (UserDefaults(suiteName: name)!, name)
    }

    @Test func comparesSemanticVersions() {
        #expect(AppVersionCheck.isNewer(candidate: "1.6.0", than: "1.5.0"))
        #expect(!AppVersionCheck.isNewer(candidate: "1.5.0", than: "1.5.0"))
        #expect(!AppVersionCheck.isNewer(candidate: "1.4.9", than: "1.5.0"))
        #expect(AppVersionCheck.compare("1.10.0", "1.9.0") == .orderedDescending)
        #expect(AppVersionCheck.isNewer(candidate: "v1.6.0", than: "1.5.0"))
        #expect(AppVersionCheck.normalizedVersion("v1.5.0") == "1.5.0")
    }

    @Test func mapsGitHubReleaseToAppUpdate() throws {
        let json = Data(#"{"tag_name":"v1.7.0","html_url":"https://github.com/Yvan7123/argus/releases/tag/v1.7.0","body":"修复更新检查","assets":[{"name":"Argus-1.7.0.zip","browser_download_url":"https://github.com/Yvan7123/argus/releases/download/v1.7.0/Argus-1.7.0.zip","size":12}]}"#.utf8)
        let github = try JSONDecoder().decode(GitHubRelease.self, from: json)
        let release = AppVersionCheck.release(from: github)
        #expect(release.version == "1.7.0")
        #expect(release.notes.contains("修复") == true)
        #expect(release.downloadName == "Argus-1.7.0.zip")
        #expect(release.url?.contains("v1.7.0") == true)
    }

    @Test func dismissesSpecificReleaseVersion() {
        let (defaults, name) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(AppVersionCheck.dismissedVersion(defaults: defaults) == nil)
        AppVersionCheck.dismiss("2.0.0", defaults: defaults)
        #expect(AppVersionCheck.dismissedVersion(defaults: defaults) == "2.0.0")
    }

    @Test func parsesBundledReleaseJSON() {
        let data = Data("""
        {"version":"1.6.0","notes":"测试说明","url":"https://example.com"}
        """.utf8)
        let release = AppVersionCheck.parseRelease(from: data)
        #expect(release?.version == "1.6.0")
        #expect(release?.notes.contains("测试") == true)
    }
}