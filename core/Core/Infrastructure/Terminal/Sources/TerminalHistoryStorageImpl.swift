import HistoryInfrastructure
import TerminalDomain

/// 플랫폼 기록 저장소(`HistoryStore`)에 터미널 기록을 둔다. 쓰지 못하면 기록 없이 계속한다(COM-009).
@MainActor
public final class TerminalHistoryStorageImpl: TerminalHistoryStorage {
    private let store: any HistoryStore

    public init(store: any HistoryStore) {
        self.store = store
    }

    public func load() async -> TerminalHistoryRecord? {
        guard let record = try? await store.load() else { return nil }
        return TerminalHistoryRecord(subject: record.subject, payload: record.payload)
    }

    public func save(_ record: TerminalHistoryRecord) async {
        try? await store.save(HistoryRecord(subject: record.subject, payload: record.payload))
    }

    public func clear() async {
        try? await store.clear()
    }
}
