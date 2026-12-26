import Foundation
import Testing
@testable import AppShelf

struct UninstallTests {
    private func fixture(in root: URL) throws -> Entry {
        let id = UUID().uuidString
        let url = root.appendingPathComponent(id + ".app")
        let contents = url.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let info = ["CFBundleIdentifier": id, "CFBundlePackageType": "APPL"]
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: contents.appendingPathComponent("Info.plist"))
        return try #require(Inventory.scan(extra: [root.path]).first { $0.identifier == id })
    }

    @Test func trashesSelectedBundleAndRescans() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let entry = try fixture(in: root)
        let trash = try fm.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: entry.url, create: false)
        let trashed = trash.appendingPathComponent(entry.url.lastPathComponent)
        try Uninstall.perform(entry, inventory: Inventory.scan(extra: [root.path]))
        #expect(!fm.fileExists(atPath: entry.id))
        #expect(!Inventory.scan(extra: [root.path]).contains { $0.id == entry.id })
        // Restore our uniquely named fixture before the temporary directory is cleaned up.
        try fm.moveItem(at: trashed, to: entry.url)
        #expect(fm.fileExists(atPath: entry.id))
    }

    @Test func refusesChangedFileAndProtectedApplications() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let entry = try fixture(in: root)
        let moved = root.appendingPathComponent("original")
        try fm.moveItem(at: entry.url, to: moved)
        try fm.copyItem(at: moved, to: entry.url)
        let current = Inventory.scan(extra: [root.path])
        #expect(throws: ActionError.self) { try Uninstall.perform(entry, inventory: current) }
        #expect(fm.fileExists(atPath: entry.id))
        let system = Entry(url: entry.url, name: "Protected fixture", identifier: entry.identifier,
                           version: entry.version, channel: .system, token: nil, fileID: Entry.fileID(at: entry.url))
        #expect(!system.allowsUninstall)
        #expect(throws: ActionError.self) { try Uninstall.perform(system, inventory: [system]) }
    }
}
