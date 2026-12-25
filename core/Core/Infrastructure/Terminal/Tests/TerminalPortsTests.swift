import HistoryInfrastructure
import HistoryTesting
import NetworkInfrastructure
import NetworkTesting
import TerminalDomain
import TerminalInfrastructure
import Testing
import TimeTesting

/// 터미널이 쓰는 기술 포트를 잇는 어댑터(COM-009, COM-010).
@MainActor
struct TerminalPortsTests {
    private final class BrokenStore: HistoryStore {
        func load() async throws(HistoryStoreError) -> HistoryRecord? { throw .unavailable }
        func save(_ record: HistoryRecord) async throws(HistoryStoreError) { throw .unavailable }
        func clear() async throws(HistoryStoreError) { throw .unavailable }
    }

    @Test func 기록을남겼을때_읽고지우면_플랫폼저장소의기록과같은지() async {
        // given
        let store = FakeHistoryStore()
        let sut = TerminalHistoryStorageImpl(store: store)
        await sut.save(TerminalHistoryRecord(subject: "user-a", payload: "기록"))

        // when
        let stored = store.record
        let loaded = await sut.load()
        await sut.clear()

        // then
        #expect(stored == HistoryRecord(subject: "user-a", payload: "기록"))
        #expect(loaded == TerminalHistoryRecord(subject: "user-a", payload: "기록"))
        #expect(store.record == nil)
    }

    @Test func 저장소를쓸수없을때_읽으면_기록없음으로보는지() async {
        // given
        let sut = TerminalHistoryStorageImpl(store: BrokenStore())

        // when
        await sut.save(TerminalHistoryRecord(subject: "user-a", payload: "기록"))
        let loaded = await sut.load()

        // then
        #expect(loaded == nil)
    }

    @Test func 기다릴때_시간이지나면_돌아오는지() async {
        // given
        let sleeper = FakeSleeper()
        let sut = PollTimerImpl(sleeper: sleeper)
        var isDone = false
        let waiting = Task { @MainActor in
            await sut.wait(for: .seconds(2))
            isDone = true
        }
        await runCurrent()

        // when
        await sleeper.advance(by: .seconds(1))
        let isDoneEarly = isDone
        await sleeper.advance(by: .seconds(1))
        await waiting.value

        // then
        #expect(!isDoneEarly)
        #expect(isDone)
    }

    @Test func 지켜보는중일때_요청이나가면_결과보다먼저닿았는지를알리는지() async {
        // given
        let transport = FakeHTTPTransport()
        let observed = ObservedTransport(base: transport)
        let sut = ServerReachabilityImpl(source: observed)
        var events: [String] = []
        sut.observe { events.append("닿음 \($0)") }

        // when
        await transport.exchange(.failure(.unreachable)) {
            _ = try? await observed.send(HTTPRequest(method: .get, path: "/me"))
            events.append("결과")
        }

        // then
        #expect(events == ["닿음 false", "결과"])
    }

    @Test func 지켜보기를그만뒀을때_서버를확인하면_묻기만하고알리지않는지() async {
        // given
        let transport = FakeHTTPTransport()
        let sut = ServerReachabilityImpl(source: ObservedTransport(base: transport))
        var events: [Bool] = []
        sut.observe { events.append($0) }
        sut.observe(nil)

        // when
        await transport.exchange(.json("{}")) { await sut.check() }

        // then
        #expect(transport.requests.map(\.path) == ["/health"])
        #expect(events.isEmpty)
    }
}
