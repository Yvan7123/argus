import Foundation

struct ToolInstall: Identifiable, Equatable {
    let name: String
    let version: String
    let path: String?
    let source: String
    let formula: String?
    var id: String { path ?? name }
}

struct CellarInstall {
    let token: String
    let version: String
    let path: String
    let resolvedPath: String
}

struct BinaryInstall {
    let path: String
    let resolvedPath: String
    let source: String
    let versionOutput: String?
}

struct JDKDescription {
    let name: String
    let version: String
    let source: String
}

struct DeveloperTools {
    var tools: [ToolInstall] = []
    var nodes: [String] = []
    var defaultNode = ""
    var jdks: [ToolInstall] = []
    var missingTools: [ToolInstall] { tools.filter { $0.path == nil } }
    var readyTools: [ToolInstall] { tools.filter { $0.path != nil } }
    static let fm = FileManager.default
    static let home = fm.homeDirectoryForCurrentUser.path
    static var nvmDir: String { ProcessInfo.processInfo.environment["NVM_DIR"] ?? home + "/.nvm" }
    static var prefix: String? { Inventory.brew.map { URL(fileURLWithPath: $0).deletingLastPathComponent().deletingLastPathComponent().path } }
    static let catalog = [("Git", "git", "git"), ("Python", "python", "python3"), ("Node.js", "node", "node"),
                          ("Go", "go", "go"), ("Rust", "rust", "rustc"), ("CMake", "cmake", "cmake"), ("jq", "jq", "jq")]
    static let nodeVersionPattern = #"^v[0-9]+\.[0-9]+\.[0-9]+$"#

    static func list(_ path: String) -> [String] {
        ((try? fm.contentsOfDirectory(atPath: path)) ?? []).filter { !$0.hasPrefix(".") }.sorted { $0.localizedStandardCompare($1) == .orderedDescending }
    }

    static func acceptedNodeVersions(_ names: [String]) -> [String] {
        names.filter { $0.range(of: nodeVersionPattern, options: .regularExpression) != nil }
            .sorted { $0.localizedStandardCompare($1) == .orderedDescending }
    }

    static func nodeVersions(in dir: String) -> [String] {
        acceptedNodeVersions(list(dir + "/versions/node")).filter { version in
            fm.isExecutableFile(atPath: dir + "/versions/node/" + version + "/bin/node")
        }
    }

    static func resolvedNodeVersion(from output: String) -> String? {
        output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .reversed()
            .first { $0.range(of: nodeVersionPattern, options: .regularExpression) != nil }
    }

    static func selectedDefaultNode(alias: String?, commandOutput: String?, available: [String]) -> String {
        if let commandOutput, let resolved = resolvedNodeVersion(from: commandOutput), available.contains(resolved) {
            return resolved
        }
        let trimmed = alias?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let resolved = resolvedNodeVersion(from: trimmed), available.contains(resolved) { return resolved }
        return available.contains(trimmed) ? trimmed : ""
    }

    static func ensureInstalled(_ version: String, available: [String]) throws {
        guard available.contains(version) else { throw ActionError(message: "所选 Node 版本已不在本机。") }
    }

    static func firstVersionLine(_ output: String) -> String? {
        output.split(separator: "\n").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    static func matchingFormulae(_ tokens: [String], formula: String) -> [String] {
        tokens.filter { $0 == formula || $0.hasPrefix(formula + "@") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func describeJDK(release: String, metadataVendor: String? = nil, metadataVersion: String? = nil, formula: String?) -> JDKDescription {
        func field(_ key: String) -> String? {
            release.split(whereSeparator: \.isNewline).first { $0.hasPrefix(key + "=") }.map {
                String($0.dropFirst(key.count + 1)).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
        }
        return JDKDescription(
            name: field("IMPLEMENTOR") ?? metadataVendor ?? "JDK",
            version: field("JAVA_VERSION") ?? metadataVersion ?? "版本未知",
            source: formula == nil ? "独立 JDK" : "Homebrew"
        )
    }

    static func discoverTools(cellar: [CellarInstall], binaries: [String: [BinaryInstall]], nodes: [String], defaultNode: String, nvmPath: String) -> [ToolInstall] {
        var result = [ToolInstall]()
        for (name, formula, _) in catalog {
            var seen = Set<String>()
            for item in cellar where item.token == formula || item.token.hasPrefix(formula + "@") {
                result.append(ToolInstall(name: name, version: item.version, path: item.path, source: "Homebrew", formula: item.token))
                seen.insert(item.resolvedPath)
            }
            for hit in binaries[formula] ?? [] {
                if seen.contains(where: { hit.resolvedPath == $0 || hit.resolvedPath.hasPrefix($0 + "/") }) { continue }
                result.append(ToolInstall(name: name, version: hit.versionOutput.flatMap(firstVersionLine) ?? "版本未知", path: hit.path, source: hit.source, formula: nil))
                seen.insert(hit.resolvedPath)
            }
            if formula == "node", !nodes.isEmpty {
                result.append(ToolInstall(name: name, version: defaultNode.isEmpty ? "已安装" : defaultNode, path: nvmPath, source: "nvm", formula: nil))
                seen.insert(nvmPath)
            }
            if seen.isEmpty {
                result.append(ToolInstall(name: name, version: "未检测到", path: nil, source: "", formula: formula))
            }
        }
        return result
    }

    static func nvm(_ version: String?, dir: String = nvmDir) throws -> String {
        let candidates = [dir + "/nvm.sh"] + (prefix.map { [$0 + "/opt/nvm/nvm.sh"] } ?? [])
        guard let script = candidates.first(where: fm.isReadableFile(atPath:)) else { throw ActionError(message: "未找到 nvm.sh。") }
        if let version { try ensureInstalled(version, available: nodeVersions(in: dir)) }
        let command = #"export NVM_DIR="$1"; . "$2" --no-use || exit 1; if [ -n "$3" ]; then nvm alias default "$3" >/dev/null || exit 1; fi; nvm version default"#
        let data = try Updates.run("/bin/bash", ["--noprofile", "--norc", "-c", command, "appshelf", dir, script, version ?? ""])
        let output = String(decoding: data, as: UTF8.self)
        guard let resolved = resolvedNodeVersion(from: output) else { throw ActionError(message: "无法读取 nvm 默认版本。") }
        if let version, resolved != version { throw ActionError(message: "nvm 返回的默认版本为 " + resolved) }
        return resolved
    }

    static func scan() -> DeveloperTools {
        var result = DeveloperTools()
        result.nodes = nodeVersions(in: nvmDir)
        if !result.nodes.isEmpty {
            let output = (try? nvm(nil)) ?? ""
            let alias = try? String(contentsOfFile: nvmDir + "/alias/default", encoding: .utf8)
            result.defaultNode = selectedDefaultNode(alias: alias, commandOutput: output, available: result.nodes)
        }
        let cellarRoot = prefix.map { $0 + "/Cellar" }
        let installed = cellarRoot.map(list) ?? []
        var cellar = [CellarInstall]()
        if let cellarRoot {
            for token in installed {
                guard let version = list(cellarRoot + "/" + token).first else { continue }
                let path = cellarRoot + "/" + token + "/" + version
                cellar.append(CellarInstall(token: token, version: version, path: path, resolvedPath: URL(fileURLWithPath: path).resolvingSymlinksInPath().path))
            }
        }
        var binaries = [String: [BinaryInstall]]()
        let dirs = [home + "/.local/bin", home + "/.cargo/bin", "/usr/local/go/bin", "/usr/local/bin", "/usr/bin"]
        for (_, formula, binary) in catalog {
            var hits = [BinaryInstall]()
            for dir in dirs {
                let path = dir + "/" + binary
                guard fm.isExecutableFile(atPath: path) else { continue }
                // Apple's developer tool launchers may prompt for installation on a fresh Mac.
                if dir == "/usr/bin" && ["git", "python3"].contains(binary) &&
                    !fm.fileExists(atPath: "/Library/Developer/CommandLineTools") && !fm.fileExists(atPath: "/Applications/Xcode.app") { continue }
                let args = binary == "go" ? ["version"] : ["--version"]
                let output = (try? Updates.run(path, args)).map { String(decoding: $0, as: UTF8.self) }
                hits.append(BinaryInstall(path: path, resolvedPath: URL(fileURLWithPath: path).resolvingSymlinksInPath().path, source: dir == "/usr/bin" ? "系统" : "独立安装", versionOutput: output))
            }
            binaries[formula] = hits
        }
        result.tools = discoverTools(cellar: cellar, binaries: binaries, nodes: result.nodes, defaultNode: result.defaultNode, nvmPath: nvmDir)

        var homes = Set<String>()
        func addJDK(_ path: String, formula: String?) {
            let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            guard fm.isExecutableFile(atPath: real + "/bin/java"), homes.insert(real).inserted else { return }
            let release = (try? String(contentsOfFile: real + "/release", encoding: .utf8)) ?? ""
            let jdk = URL(fileURLWithPath: real).deletingLastPathComponent().deletingLastPathComponent()
            let metadata = Bundle(url: jdk)?.infoDictionary?["JavaVM"] as? [String: Any]
            let described = describeJDK(release: release, metadataVendor: metadata?["JVMVendor"] as? String, metadataVersion: metadata?["JVMVersion"] as? String, formula: formula)
            result.jdks.append(ToolInstall(name: described.name, version: described.version, path: real, source: described.source, formula: formula))
        }
        if let prefix {
            for token in matchingFormulae(installed, formula: "openjdk") {
                addJDK(prefix + "/opt/" + token + "/libexec/openjdk.jdk/Contents/Home", formula: token)
            }
        }
        for root in [home + "/Library/Java/JavaVirtualMachines", "/Library/Java/JavaVirtualMachines"] {
            for jdk in list(root) { addJDK(root + "/" + jdk + "/Contents/Home", formula: nil) }
        }
        return result
    }
}
