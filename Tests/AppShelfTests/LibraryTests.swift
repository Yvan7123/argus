import Foundation
import Testing
@testable import AppShelf

struct LibraryTests {
    @Test func testOutdatedReport() throws {
        let report = Data(#"{"formulae":[{"name":"ignored"}],"casks":[{"name":"team/tools/example","current_version":"2.0"}]}"#.utf8)
        #expect(try Updates.versions(from: report) == ["example": "2.0"])
        #expect(throws: DecodingError.self) { try Updates.versions(from: Data("{}".utf8)) }
    }

    @Test func testScanCustomFolderOnceAndSkipEmbeddedApps() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["Folder/Sample.app", "Folder/Sample.app/Contents/Helpers/Helper.app"] {
            let contents = root.appendingPathComponent(name + "/Contents")
            try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
            let info = ["CFBundleIdentifier": "example.test", "CFBundleShortVersionString": "1.2", "CFBundlePackageType": "APPL"]
            let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            try data.write(to: contents.appendingPathComponent("Info.plist"))
        }
        let found = Inventory.scan(extra: [root.path, root.path]).filter { $0.identifier == "example.test" }
        #expect(found.map(\.name) == ["Sample"])
        #expect(found.first?.version == "1.2")
        #expect(found.first?.channel == .direct)
    }
}
