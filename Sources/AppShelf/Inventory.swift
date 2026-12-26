import AppKit

enum Channel: String, CaseIterable {
    case brew = "Homebrew", store = "App Store", system = "macOS", direct = "独立安装"
    var symbol: String {
        switch self {
        case .brew: return "shippingbox"
        case .store: return "bag"
        case .system: return "desktopcomputer"
        case .direct: return "square.stack.3d.up"
        }
    }
}

struct Entry: Identifiable {
    let url: URL
    let name: String
    let identifier: String
    let version: String
    let channel: Channel
    let token: String?
    let fileID: AnyHashable?
    var id: String { url.path }

    static func fileID(at url: URL) -> AnyHashable? {
        (try? url.resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier as? AnyHashable
    }
}

enum Inventory {
    static let fm = FileManager.default
    static let roots = ["/Applications", "/System/Applications", "/System/Library/CoreServices/Applications",
                        fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path]
    static var brew: String? {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].first(where: fm.isExecutableFile(atPath:))
    }
    static func scan(extra: [String]) -> [Entry] {
        var casks = [String: String]()
        if let brew {
            let room = URL(fileURLWithPath: brew).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Caskroom")
            for token in (try? fm.contentsOfDirectory(atPath: room.path)) ?? [] {
                let iterator = fm.enumerator(at: room.appendingPathComponent(token), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
                while let item = iterator?.nextObject() as? URL {
                    if item.pathExtension.lowercased() == "app" {
                        casks[item.resolvingSymlinksInPath().path] = token
                        iterator?.skipDescendants()
                    }
                }
            }
        }
        var seen = Set<String>()
        var entries = [Entry]()
        for root in roots + extra {
            let iterator = fm.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let url = iterator?.nextObject() as? URL {
                guard url.pathExtension.lowercased() == "app" else { continue }
                iterator?.skipDescendants()
                let path = url.resolvingSymlinksInPath().path
                guard seen.insert(path).inserted, let bundle = Bundle(url: url) else { continue }
                let token = casks[path]
                let system = path.hasPrefix("/System/") || (url.path == "/Applications/Safari.app" && bundle.bundleIdentifier == "com.apple.Safari")
                let receipt = fm.fileExists(atPath: url.appendingPathComponent("Contents/_MASReceipt/receipt").path)
                let info = bundle.infoDictionary ?? [:]
                let localized = bundle.localizedInfoDictionary ?? [:]
                let name = localized["CFBundleDisplayName"] as? String ?? info["CFBundleDisplayName"] as? String ?? url.deletingPathExtension().lastPathComponent
                entries.append(Entry(url: url, name: name, identifier: bundle.bundleIdentifier ?? "", version: info["CFBundleShortVersionString"] as? String ?? info["CFBundleVersion"] as? String ?? "—", channel: token != nil ? .brew : system ? .system : receipt ? .store : .direct, token: token, fileID: Entry.fileID(at: url)))
            }
        }
        return entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
