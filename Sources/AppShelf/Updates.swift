import Foundation

struct ActionError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

enum Updates {
    static func run(_ brew: String, _ arguments: [String], output: ((String) -> Void)? = nil) throws -> Data {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: brew)
        proc.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = URL(fileURLWithPath: brew).deletingLastPathComponent().path + ":/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["HOMEBREW_NO_AUTOREMOVE"] = "1"
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"
        proc.environment = env
        proc.standardInput = FileHandle.nullDevice
        let stdout = Pipe()
        proc.standardOutput = stdout
        if let output {
            proc.standardError = stdout
            try proc.run()
            var tail = Data()
            var pending = Data()
            while true {
                let chunk = stdout.fileHandleForReading.availableData
                if chunk.isEmpty { break }
                tail.append(chunk)
                tail = Data(tail.suffix(6000))
                pending.append(chunk)
                if let end = pending.lastIndex(where: { $0 == 10 || $0 == 13 }) {
                    output(String(decoding: pending[...end], as: UTF8.self))
                    pending.removeSubrange(...end)
                }
                if pending.count > 8192 {
                    output(String(decoding: pending, as: UTF8.self))
                    pending.removeAll()
                }
            }
            if !pending.isEmpty { output(String(decoding: pending, as: UTF8.self)) }
            proc.waitUntilExit()
            guard proc.terminationStatus == 0 else {
                throw ActionError(message: "Homebrew 退出码 \(proc.terminationStatus)\n" + String(decoding: tail.suffix(1800), as: UTF8.self))
            }
            return tail
        }
        let log = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data().write(to: log)
        defer { try? FileManager.default.removeItem(at: log) }
        let err = try FileHandle(forWritingTo: log)
        defer { try? err.close() }
        proc.standardError = err
        try proc.run()
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else {
            let detail = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
            throw ActionError(message: detail.isEmpty ? "Homebrew 命令失败（退出码 \(proc.terminationStatus)）" : String(detail.suffix(1800)))
        }
        return data
    }

    struct Report: Decodable {
        struct Cask: Decodable { let name: String; let current_version: String }
        let casks: [Cask]
    }
    static func versions(from data: Data) throws -> [String: String] {
        let report = try JSONDecoder().decode(Report.self, from: data)
        return report.casks.reduce(into: [:]) { result, item in
            result[String(item.name.split(separator: "/").last ?? Substring(item.name))] = item.current_version
        }
    }
    static func check(_ brew: String, refresh: Bool, output: ((String) -> Void)? = nil) throws -> [String: String] {
        if refresh { _ = try run(brew, ["update"], output: output) }
        return try versions(from: run(brew, ["outdated", "--cask", "--greedy-auto-updates", "--json=v2"]))
    }
}
