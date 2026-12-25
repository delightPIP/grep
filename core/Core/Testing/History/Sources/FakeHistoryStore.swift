import HistoryInfrastructure

/// 메모리에만 남기는 기록 저장소.
@MainActor
public final class FakeHistoryStore: HistoryStore {
    public var record: HistoryRecord?
    /// 켜면 `load()`가 `releaseLoad()`까지 기다린다. 되살리는 중에 끼어드는 입력·응답을 만든다.
    public var holdsLoad = false
    private var heldLoads: [CheckedContinuation<Void, Never>] = []

    public init(record: HistoryRecord? = nil) {
        self.record = record
    }

    public func load() async throws(HistoryStoreError) -> HistoryRecord? {
        // 실제 저장소처럼 부른 때의 기록을 읽는다. 기다리는 동안 쓴 기록은 섞지 않는다.
        let loaded = record
        if holdsLoad { await withCheckedContinuation { heldLoads.append($0) } }
        return loaded
    }

    /// 기다리던 `load()`를 놓는다.
    public func releaseLoad() {
        holdsLoad = false
        let held = heldLoads
        heldLoads = []
        held.forEach { $0.resume() }
    }

    public func save(_ record: HistoryRecord) async throws(HistoryStoreError) { self.record = record }

    public func clear() async throws(HistoryStoreError) { record = nil }
}
