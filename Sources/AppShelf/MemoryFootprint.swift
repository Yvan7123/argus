import AppKit
import Darwin

enum MemoryFootprint {
    static func residentMegabytes(forAppPath path: String) -> Double? {
        let target = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        guard let app = NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleURL?.resolvingSymlinksInPath().path == target
        }) else { return nil }
        return residentMegabytes(pid: app.processIdentifier)
    }

    static func residentMegabytes(pid: pid_t) -> Double? {
        var info = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.size)
        let read = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size)
        guard read == size else { return nil }
        return Double(info.pti_resident_size) / 1_048_576.0
    }

    static func format(_ megabytes: Double?) -> String {
        guard let megabytes else { return "未运行" }
        if megabytes < 1024 { return String(format: "%.0f MB", megabytes) }
        return String(format: "%.1f GB", megabytes / 1024)
    }
}