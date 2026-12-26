import TerminalDomain
import TimeTesting

/// 메모리에만 남기는 `TerminalHistoryStorage`.
@MainActor
public final class FakeTerminalHistoryStorage: TerminalHistoryStorage {
    public var record: TerminalHistoryRecord?
    /// 켜면 `load()`가 `releaseLoad()`까지 기다린다. 되살리는 중에 끼어드는 입력·응답을 만든다.
    public var holdsLoad = false
    private var heldLoads: [CheckedContinuation<Void, Never>] = []

    public init(record: TerminalHistoryRecord? = nil) {
        self.record = record
    }

    public func load() async -> TerminalHistoryRecord? {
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

    public func save(_ record: TerminalHistoryRecord) async { self.record = record }

    public func clear() async { record = nil }
}

/// 테스트가 시간을 앞당기는 `PollTimer`. 기다린 시간을 차례대로 남긴다.
@MainActor
public final class FakePollTimer: PollTimer {
    public private(set) var waited: [Duration] = []
    private let sleeper = FakeSleeper()

    public init() {}

    public func wait(for duration: Duration) async {
        waited.append(duration)
        await sleeper.sleep(for: duration)
    }

    /// 시간을 `duration`만큼 앞당기고, 깨어난 Task가 다음 대기 지점까지 돌게 한다.
    public func advance(by duration: Duration) async { await sleeper.advance(by: duration) }
}

/// 테스트가 신호를 보내는 `ServerReachability`.
@MainActor
public final class FakeServerReachability: ServerReachability {
    public private(set) var checkCount = 0
    /// 있으면 `check()`마다 이 값을 알린다. 서버가 다시 답하는 때를 만든다.
    public var checkResult: Bool?
    private var onObserved: (@MainActor (Bool) -> Void)?

    public init() {}

    public func observe(_ onObserved: (@MainActor (_ isReachable: Bool) -> Void)?) { self.onObserved = onObserved }

    public func check() async {
        checkCount += 1
        if let checkResult { signal(checkResult) }
    }

    /// 요청이 서버에 닿았는지를 알린다. 지켜보는 곳이 없으면 아무 일도 없다.
    public func signal(_ isReachable: Bool) { onObserved?(isReachable) }
}
