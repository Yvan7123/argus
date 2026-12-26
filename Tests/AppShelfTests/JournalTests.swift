import Foundation
import Testing
@testable import AppShelf

@MainActor
struct JournalTests {
    private func isolatedDefaults() -> (UserDefaults, String) {
        let name = "local.appshelf.tests." + UUID().uuidString
        return (UserDefaults(suiteName: name)!, name)
    }

    @Test func recordsOutputAndPersistsFinishedWork() {
        let (defaults, name) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let journal = Journal(defaults: defaults)
        let id = journal.begin("扫描应用")
        journal.append("扫描到 3 个应用。\n", to: id)
        journal.finish(id, .done, "已读取本地目录")
        #expect(journal.entries.count == 1)
        #expect(journal.entries[0].title == "扫描应用")
        #expect(journal.entries[0].outcome == .done)
        #expect(journal.entries[0].output.contains("扫描到 3 个应用。"))
        #expect(journal.entries[0].output.contains("已读取本地目录"))

        let reloaded = Journal(defaults: defaults)
        #expect(reloaded.entries.count == 1)
        #expect(reloaded.entries[0].outcome == .done)
        #expect(reloaded.entries[0].output.contains("扫描到 3 个应用。"))
    }

    @Test func marksUnfinishedWorkInterruptedAfterReload() {
        let (defaults, name) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let journal = Journal(defaults: defaults)
        let id = journal.begin("更新 LocalSend")
        journal.append("1.18.2 → 1.19.1\n", to: id)
        let reloaded = Journal(defaults: defaults)
        #expect(reloaded.entries.count == 1)
        #expect(reloaded.entries[0].outcome == .interrupted)
        #expect(reloaded.entries[0].output.contains("1.18.2 → 1.19.1"))
    }

    @Test func keepsNewestFortyEntriesAndIgnoresUnknownIDs() {
        let (defaults, name) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let journal = Journal(defaults: defaults)
        for index in 0..<45 { _ = journal.begin("操作 \(index)") }
        journal.append("不应写入", to: UUID())
        #expect(journal.entries.count == 40)
        #expect(journal.entries.first?.title == "操作 44")
        #expect(journal.entries.last?.title == "操作 5")
        #expect(journal.entries.allSatisfy { $0.output.isEmpty })
    }

    @Test func recordsFailedOutcome() {
        let (defaults, name) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let journal = Journal(defaults: defaults)
        let id = journal.begin("卸载 Sample")
        journal.finish(id, .failed, "请先退出「Sample」，再试一次。")
        #expect(journal.entries[0].outcome == .failed)
        #expect(journal.entries[0].output.contains("请先退出「Sample」"))
    }
}
