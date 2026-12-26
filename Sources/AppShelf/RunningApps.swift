import AppKit

enum RunningApps {
    static func normalizedBundlePath(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    }

    static func runningApplication(matchingAppPath path: String) -> NSRunningApplication? {
        let target = normalizedBundlePath(path)
        return NSWorkspace.shared.runningApplications.first {
            guard let bundle = $0.bundleURL else { return false }
            return bundle.resolvingSymlinksInPath().path == target
        }
    }

    static func isRunning(appPath path: String) -> Bool {
        runningApplication(matchingAppPath: path) != nil
    }

    static func runningBundlePaths() -> Set<String> {
        Set(
            NSWorkspace.shared.runningApplications.compactMap {
                $0.bundleURL?.resolvingSymlinksInPath().path
            }
        )
    }
}

@MainActor
final class RunningAppsObserver: ObservableObject {
    @Published private(set) var paths = RunningApps.runningBundlePaths()
    private var observers = [NSObjectProtocol]()

    init() {
        let center = NSWorkspace.shared.notificationCenter
        let refresh = { [weak self] in
            Task { @MainActor in self?.paths = RunningApps.runningBundlePaths() }
        }
        observers = [
            center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { _ in refresh() },
            center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { _ in refresh() },
        ]
        refresh()
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        for token in observers { center.removeObserver(token) }
    }

    func isRunning(appPath: String) -> Bool {
        paths.contains(RunningApps.normalizedBundlePath(appPath))
    }
}