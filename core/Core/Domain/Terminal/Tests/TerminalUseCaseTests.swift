import TerminalDomain
import TerminalTesting
import Testing
import TimeTesting

/// 터미널 기록·기다리기·서버 도달 UseCase(COM-009, COM-010, ARC-005 규칙 10).
@MainActor
struct TerminalUseCaseTests {
    private let storage = FakeTerminalHistoryStorage()

    @Test(arguments: [
        (nil, TerminalHistoryLoad.empty),
        (TerminalHistoryRecord(subject: "user-a", payload: "기록"), .saved(payload: "기록")),
        (TerminalHistoryRecord(subject: "user-b", payload: "기록"), .otherAccount),
    ] as [(TerminalHistoryRecord?, TerminalHistoryLoad)])
    func 남긴기록이있을때_읽으면_같은계정의것만돌려주는지(record: TerminalHistoryRecord?, expected: TerminalHistoryLoad) async {
        // given: 다른 계정의 기록은 보이지 않는다(COM-009 규칙 3)
        storage.record = record
        let sut = LoadTerminalHistoryUseCaseImpl(storage: storage)

        // when
        let load = await sut.execute(subject: "user-a")

        // then
        #expect(load == expected)
    }

    @Test func 기록이있을때_남기고지우면_저장소에그대로하는지() async {
        // given
        let record = TerminalHistoryRecord(subject: "user-a", payload: "기록")

        // when
        await SaveTerminalHistoryUseCaseImpl(storage: storage).execute(record)
        let saved = storage.record
        await ClearTerminalHistoryUseCaseImpl(storage: storage).execute()

        // then
        #expect(saved == record)
        #expect(storage.record == nil)
    }

    @Test(arguments: [
        (TerminalPoll.itemStatus, Duration.seconds(2)), (.importProgress, .seconds(2)), (.reconnect, .seconds(5)),
    ])
    func 다시물을것이있을때_기다리면_정책의주기만큼기다리는지(poll: TerminalPoll, interval: Duration) async {
        // given: 처리 중 자료 2초(ARC-005 규칙 10), 다시 연결 5초(COM-010)
        let timer = FakePollTimer()
        let sut = WaitForPollUseCaseImpl(timer: timer)
        var isDone = false
        let waiting = Task { @MainActor in
            await sut.execute(poll)
            isDone = true
        }
        await runCurrent()

        // when
        let isDoneEarly = isDone
        await timer.advance(by: interval)
        await waiting.value

        // then
        #expect(!isDoneEarly)
        #expect(isDone)
        #expect(timer.waited == [interval])
    }

    @Test func 서버도달을지켜볼때_신호가오면_알리고그만두면알리지않는지() {
        // given
        let reachability = FakeServerReachability()
        let sut = ObserveReachabilityUseCaseImpl(reachability: reachability)
        var observed: [Bool] = []
        sut.execute { observed.append($0) }

        // when
        reachability.signal(false)
        reachability.signal(true)
        sut.execute(nil)
        reachability.signal(false)

        // then
        #expect(observed == [false, true])
    }

    @Test func 서버도달을확인하면_한번묻는지() async {
        // given
        let reachability = FakeServerReachability()

        // when
        await CheckReachabilityUseCaseImpl(reachability: reachability).execute()

        // then
        #expect(reachability.checkCount == 1)
    }
}
