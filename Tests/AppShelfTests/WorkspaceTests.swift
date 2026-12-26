import Foundation
import Testing
@testable import AppShelf

@MainActor
struct WorkspaceTests {
    @Test func detailAppearsOnlyForASelectionInTheCurrentPane() {
        let workspace = Workspace()
        #expect(!workspace.detailMatchesPane)

        workspace.show(.apps)
        #expect(!workspace.detailMatchesPane)

        workspace.inspector = .app("/Applications/Example.app")
        #expect(workspace.detailMatchesPane)

        workspace.show(.discover)
        #expect(workspace.inspector == nil)
        #expect(!workspace.detailMatchesPane)

        workspace.inspector = .discover("ghostty")
        #expect(workspace.detailMatchesPane)

        workspace.show(.updates)
        #expect(workspace.inspector == nil)

        workspace.inspector = .app("/Applications/Example.app")
        #expect(workspace.detailMatchesPane)

        workspace.show(.developer)
        #expect(workspace.inspector == nil)
        workspace.inspector = .tool("git")
        #expect(workspace.detailMatchesPane)
        workspace.inspector = .node("v20.0.0")
        #expect(workspace.detailMatchesPane)

        workspace.show(.journal)
        #expect(workspace.inspector == nil)
        workspace.inspector = .activity(UUID())
        #expect(workspace.detailMatchesPane)

        workspace.clearDetail()
        #expect(!workspace.detailMatchesPane)
    }

    @Test func switchingPaneClearsThePreviousSelection() {
        let workspace = Workspace()
        workspace.show(.apps)
        workspace.inspector = .app("/Applications/Example.app")
        workspace.show(.updates)
        #expect(workspace.inspector == nil)
        #expect(!workspace.detailMatchesPane)
    }

    @Test func openingAJournalEntryKeepsThatRecordSelected() {
        let workspace = Workspace()
        let id = UUID()
        workspace.show(.journal)
        workspace.inspector = .activity(id)
        #expect(workspace.inspector == .activity(id))
        #expect(workspace.detailMatchesPane)
    }
}
