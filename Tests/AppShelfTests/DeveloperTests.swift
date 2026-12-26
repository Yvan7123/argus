import AppKit
import Foundation
import Testing
@testable import AppShelf

struct DeveloperTests {
    @Test func parsesInstalledNodeVersionNames() {
        let names = ["v20.11.1", "v8.17.0", "v24.22.3", "v20.11", "node-v20", "v1.2.3-rc", ".hidden"]
        #expect(DeveloperTools.acceptedNodeVersions(names) == ["v24.22.3", "v20.11.1", "v8.17.0"])
    }

    @Test func selectsDefaultNodeFromCommandOutputThenAlias() {
        let available = ["v24.22.3", "v20.11.1", "v18.20.4"]
        #expect(DeveloperTools.selectedDefaultNode(alias: "v20.11.1", commandOutput: "Now using node\nv24.22.3\n", available: available) == "v24.22.3")
        #expect(DeveloperTools.selectedDefaultNode(alias: "v20.11.1\n", commandOutput: "system\n", available: available) == "v20.11.1")
        #expect(DeveloperTools.selectedDefaultNode(alias: "lts/*", commandOutput: nil, available: available) == "")
        #expect(DeveloperTools.selectedDefaultNode(alias: "v16.0.0", commandOutput: "N/A", available: available) == "")
        #expect(DeveloperTools.resolvedNodeVersion(from: "warning\nv20.11.1\n") == "v20.11.1")
        #expect(DeveloperTools.resolvedNodeVersion(from: "system") == nil)
    }

    @Test func rejectsSwitchingToMissingNodeVersion() {
        #expect(throws: ActionError.self) {
            try DeveloperTools.ensureInstalled("v16.0.0", available: ["v20.11.1"])
        }
        #expect(throws: Never.self) {
            try DeveloperTools.ensureInstalled("v20.11.1", available: ["v20.11.1", "v24.22.3"])
        }
    }

    @Test func classifiesHomebrewAndIndependentJDKs() {
        let homebrew = DeveloperTools.describeJDK(release: """
        IMPLEMENTOR="Homebrew"
        JAVA_VERSION="21.0.5"
        """, formula: "openjdk")
        #expect(homebrew.name == "Homebrew")
        #expect(homebrew.version == "21.0.5")
        #expect(homebrew.source == "Homebrew")

        let independent = DeveloperTools.describeJDK(release: """
        IMPLEMENTOR="Microsoft"
        JAVA_VERSION="21.0.12"
        """, formula: nil)
        #expect(independent.name == "Microsoft")
        #expect(independent.version == "21.0.12")
        #expect(independent.source == "独立 JDK")

        let fallback = DeveloperTools.describeJDK(release: "", metadataVendor: "Oracle", metadataVersion: "17.0.1", formula: "openjdk@17")
        #expect(fallback.name == "Oracle")
        #expect(fallback.version == "17.0.1")
        #expect(fallback.source == "Homebrew")
    }

    @Test func matchesVersionedHomebrewFormulae() {
        let tokens = ["git", "git-lfs", "python", "python@3.13", "node", "node@20", "openjdk", "openjdk@17", "jq"]
        #expect(DeveloperTools.matchingFormulae(tokens, formula: "git") == ["git"])
        #expect(DeveloperTools.matchingFormulae(tokens, formula: "python") == ["python", "python@3.13"])
        #expect(DeveloperTools.matchingFormulae(tokens, formula: "node") == ["node", "node@20"])
        #expect(DeveloperTools.matchingFormulae(tokens, formula: "openjdk") == ["openjdk", "openjdk@17"])
    }

    @Test func discoversToolsFromParsedInstallsWithoutRunningCommands() {
        let tools = DeveloperTools.discoverTools(
            cellar: [
                CellarInstall(token: "python@3.13", version: "3.13.2", path: "/opt/homebrew/Cellar/python@3.13/3.13.2", resolvedPath: "/opt/homebrew/Cellar/python@3.13/3.13.2"),
                CellarInstall(token: "git-lfs", version: "3.6.0", path: "/opt/homebrew/Cellar/git-lfs/3.6.0", resolvedPath: "/opt/homebrew/Cellar/git-lfs/3.6.0")
            ],
            binaries: [
                "python": [BinaryInstall(path: "/opt/homebrew/Cellar/python@3.13/3.13.2/bin/python3", resolvedPath: "/opt/homebrew/Cellar/python@3.13/3.13.2/bin/python3", source: "Homebrew", versionOutput: "Python 3.13.2\n")],
                "git": [BinaryInstall(path: "/usr/bin/git", resolvedPath: "/usr/bin/git", source: "系统", versionOutput: "git version 2.39.0\n")],
                "node": [BinaryInstall(path: "/usr/local/bin/node", resolvedPath: "/usr/local/bin/node", source: "独立安装", versionOutput: "v20.11.1\n")],
                "go": [],
                "rust": [],
                "cmake": [],
                "jq": []
            ],
            nodes: ["v24.22.3", "v20.11.1"],
            defaultNode: "v20.11.1",
            nvmPath: "/Users/example/.nvm"
        )

        let python = tools.filter { $0.name == "Python" }
        #expect(python.map(\.source) == ["Homebrew"])
        #expect(python.first?.formula == "python@3.13")
        #expect(python.first?.version == "3.13.2")

        let git = tools.filter { $0.name == "Git" }
        #expect(git.map(\.source) == ["系统"])
        #expect(git.first?.version == "git version 2.39.0")
        #expect(git.first?.formula == nil)

        let node = tools.filter { $0.name == "Node.js" }
        #expect(node.map(\.source) == ["独立安装", "nvm"])
        #expect(node.last?.version == "v20.11.1")
        #expect(node.last?.path == "/Users/example/.nvm")

        #expect(tools.contains { $0.name == "Go" && $0.version == "未检测到" && $0.formula == "go" })
        #expect(tools.contains { $0.name == "jq" && $0.version == "未检测到" })
        #expect(!tools.contains { $0.formula == "git-lfs" })
    }

    @Test func seagullAssetIsBlackAndWhite() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Sources/AppShelf/Assets/Seagull.png"))
        let image = try #require(NSBitmapImageRep(data: data))
        var colored = 0
        for y in 0..<image.pixelsHigh {
            for x in 0..<image.pixelsWide {
                guard let color = image.colorAt(x: x, y: y) else { continue }
                let converted = color.usingColorSpace(.deviceRGB) ?? color
                if converted.alphaComponent < 0.04 { continue }
                let channels = [converted.redComponent, converted.greenComponent, converted.blueComponent]
                if (channels.max() ?? 0) - (channels.min() ?? 0) > 0.02 { colored += 1 }
            }
        }
        #expect(colored == 0)
    }
}
