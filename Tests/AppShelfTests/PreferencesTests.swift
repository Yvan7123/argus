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