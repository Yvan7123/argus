import SwiftUI

struct ActivityEntry: Identifiable, Codable {
    enum Outcome: String, Codable { case running = "进行中", done = "已完成", failed = "失败", interrupted = "结果未确认" }
    let id: UUID
    let title: String
    let start: Date
    var outcome: Outcome = .running
    var output = ""
}

@MainActor final class Journal: ObservableObject {
    @Published private(set) var entries: [ActivityEntry]
    private let defaults: UserDefaults
    private let key = "operationHistory"
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        entries = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([ActivityEntry].self, from: $0) } ?? []
        for i in entries.indices where entries[i].outcome == .running {
            entries[i].outcome = .interrupted
        }
        save()
    }

    func begin(_ title: String) -> UUID {
        let entry = ActivityEntry(id: UUID(), title: title, start: Date())
        entries = [entry] + Array(entries.prefix(39))
        save()
        return entry.id
    }

    func append(_ message: String, to id: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].output = String((entries[i].output + message).suffix(6000))
        save()
    }

    func finish(_ id: UUID, _ result: ActivityEntry.Outcome, _ message: String) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        append("\n" + message, to: id)
        entries[i].outcome = result
        save()
    }

    // The process reader runs on a worker thread. Deliver output before reporting completion.
    func reporter(for id: UUID) -> (String) -> Void {
        { message in DispatchQueue.main.sync { self.append(message, to: id) } }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: key) }
    }
}

struct JournalList: View {
    @ObservedObject var journal: Journal
    @Binding var selection: InspectorItem?

    var body: some View {
        let items = journal.entries
        Group {
            if items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "list.bullet.rectangle").font(.largeTitle).foregroundStyle(.secondary)
                    Text("暂无操作记录")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $selection) {
                    ForEach(items) { item in
                        HStack(spacing: 10) {
                            outcomeIcon(item.outcome)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title).font(.body.weight(.medium))
                                Text(item.start.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.outcome.rawValue)
                                .font(.caption)
                                .foregroundStyle(item.outcome == .failed ? Color.red : Color.secondary)
                        }
                        .padding(.vertical, 4)
                        .tag(InspectorItem.activity(item.id))
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    @ViewBuilder
    private func outcomeIcon(_ outcome: ActivityEntry.Outcome) -> some View {
        switch outcome {
        case .running:
            ProgressView().controlSize(.small).frame(width: 16)
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(ShelfStyle.accent)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .interrupted:
            Image(systemName: "questionmark.circle.fill").foregroundStyle(.orange)
        }
    }
}
