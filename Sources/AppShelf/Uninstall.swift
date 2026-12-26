import AppKit

extension Entry {
    var allowsUninstall: Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL
        return channel != .system && !target.path.hasPrefix("/System/") &&
            target != Bundle.main.bundleURL.resolvingSymlinksInPath().standardizedFileURL &&
            identifier != "local.appshelf.manager"
    }

    var uninstallMessage: String {
        if let token {
            return "Homebrew 将卸载整个软件包「\(token)」，包括它安装的其他应用或组件。"
        }
        return "将此应用移到废纸篓。清空废纸篓前，可以在 Finder 中将它放回原处。"
    }
}

enum Uninstall {
    static func perform(_ selected: Entry, inventory: [Entry], output: ((String) -> Void)? = nil) throws {
        guard let current = inventory.first(where: { $0.id == selected.id }),
              current.allowsUninstall, selected.allowsUninstall,
              current.channel == selected.channel, current.token == selected.token,
              current.identifier == selected.identifier, let expectedID = selected.fileID,
              current.fileID == expectedID, Entry.fileID(at: URL(fileURLWithPath: selected.id)) == expectedID else {
            throw ActionError(message: "应用的位置、安装来源或文件已变化，或此应用受保护。请重新查看应用列表。")
        }
        let affected = inventory.filter { $0.id == current.id || (current.token != nil && $0.token == current.token) }
        guard affected.allSatisfy(\.allowsUninstall) else {
            throw ActionError(message: "这个软件包包含受保护的应用。")
        }
        let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.resolvingSymlinksInPath().path })
        if let active = affected.first(where: { running.contains($0.url.resolvingSymlinksInPath().path) }) {
            throw ActionError(message: "请先退出「\(active.name)」，再试一次。")
        }
        if current.channel == .brew {
            guard let token = current.token, !token.hasPrefix("-"), let brew = Inventory.brew else {
                throw ActionError(message: "无法找到 Homebrew 或对应的软件包。")
            }
            _ = try Updates.run(brew, ["uninstall", "--cask", token], output: output)
        } else {
            try FileManager.default.trashItem(at: current.url, resultingItemURL: nil)
        }
    }
}
