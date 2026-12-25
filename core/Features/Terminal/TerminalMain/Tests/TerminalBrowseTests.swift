import CommonDomain
import FeatureTerminalInterface
import FeatureTerminalTesting
import ItemDomain
import SearchDomain
import SearchTesting
import Testing
import TimeTesting

@testable import FeatureTerminal

/// #60: `최근`, 더 보기, 처리 중 자료 폴링(ARC-005 규칙 10), 연결 끊김과 다시 연결(COM-010).
@MainActor
struct TerminalBrowseTests {
    private let fixture = TerminalFixture()
    private var stubs: TerminalUseCaseStubs { fixture.stubs }
    private var listener: FakeTerminalListener { fixture.listener }
    private var state: TerminalViewState { fixture.state }

    /// 부모가 자료 수(34)를 넘긴 터미널 화면.
    private func attachLoaded() async {
        await fixture.attach()
    }

    private func send(_ action: TerminalViewAction) async {
        await fixture.send(action)
    }

    private static func item(_ number: Int, status: ItemStatus = .ready, summary: String? = "요약") -> ItemSummary {
        TerminalFixture.item(number, status: status, summary: summary)
    }

    private static func recentCall(_ limit: Int, cursor: String? = nil) -> FetchRecentItemsCall {
        FetchRecentItemsCall(limit: limit, cursor: cursor, period: nil)
    }

    // MARK: 최근

    @Test func 터미널화면일때_최근을치면_친줄을찍고입력줄을비우고10건을요청하는지() async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: "최근"))

        // then
        #expect(state.lines == [.prompt(text: "최근")])
        #expect(state.input == "")
        #expect(stubs.fetchRecentItems.received == [Self.recentCall(10)])
    }

    @Test(arguments: [("최근 20", 20), ("recent 3", 3), ("최근 80", 50)])
    func 터미널화면일때_개수를붙여최근을치면_그개수를50건까지요청하는지(typed: String, limit: Int) async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: typed))

        // then
        #expect(stubs.fetchRecentItems.received == [Self.recentCall(limit)])
    }

    @Test func 최근을기다릴때_다음쪽이없는목록이오면_더보기없는목록줄을찍는지() async {
        // given
        let items = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(items))

        // then
        #expect(state.lines == [.prompt(text: "최근"), .recentList(items: items, hasMore: false)])
    }

    @Test func 최근을기다릴때_다음쪽이있는목록이오면_더보기있는목록줄을찍는지() async {
        // given
        let items = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(items, nextCursor: "33"))

        // then
        #expect(state.lines.last == .recentList(items: items, hasMore: true))
    }

    @Test(arguments: [CommandFailure.disconnected, .timedOut, .serverError])
    func 최근을기다릴때_받지못하면_명령실패와다시칠명령을찍는지(reason: CommandFailure) async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근 20"))

        // when
        await fixture.respond(\.fetchRecentItems, .failed(reason))

        // then
        #expect(state.lines == [.prompt(text: "최근 20"), .commandFailed(command: .recent, reason: reason, retry: "최근 20")])
    }

    @Test func 최근을기다릴때_세션이만료됐다고오면_친줄을들려만료를알리는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, .sessionExpired)

        // then
        #expect(listener.expiredInputs == ["최근"])
    }

    // MARK: 더 보기

    @Test func 더보기있는목록일때_더보기를누르면_받아둔커서와같은개수로다음쪽을요청하는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34), Self.item(33)], nextCursor: "33"))

        // when
        await send(.moreRequested)

        // then
        #expect(stubs.fetchRecentItems.received.last == Self.recentCall(2, cursor: "33"))
    }

    @Test func 다음쪽을기다릴때_마지막쪽이오면_같은목록줄에이어붙이고더보기를빼는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        let second = [Self.item(32)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(first, nextCursor: "33"))
        await send(.moreRequested)

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(second))

        // then
        #expect(state.lines == [.prompt(text: "최근 2"), .recentList(items: first + second, hasMore: false)])
    }

    @Test func 다음쪽을기다릴때_더보기를또누르면_요청을한번만보내는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34), Self.item(33)], nextCursor: "33"))
        await send(.moreRequested)
        let requestCount = stubs.requestCount

        // when
        await send(.moreRequested)

        // then
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 더보기없는목록일때_더보기를누르면_아무것도요청하지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34)]))
        let requestCount = stubs.requestCount

        // when
        await send(.moreRequested)

        // then
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 다음쪽을기다릴때_서버에닿지못하면_목록은두고명령실패를찍는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(first, nextCursor: "33"))
        await send(.moreRequested)

        // when
        await fixture.respond(\.fetchRecentItems, .failed(.timedOut))

        // then
        #expect(state.lines == [
            .prompt(text: "최근 2"),
            .recentList(items: first, hasMore: true),
            .commandFailed(command: .recent, reason: .timedOut, retry: "최근 2"),
        ])
    }

    @Test func 더보기있는목록이있을때_최근을다시쳐새목록이오면_앞목록의더보기를빼는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(first, nextCursor: "33"))
        await send(.submitted(text: "최근 1"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34)], nextCursor: "34"))

        // then
        #expect(state.lines == [
            .prompt(text: "최근 2"),
            .recentList(items: first, hasMore: false),
            .prompt(text: "최근 1"),
            .recentList(items: [Self.item(34)], hasMore: true),
        ])
    }

    @Test func 앞목록의다음쪽을기다릴때_새목록의더보기를누르면_새목록의다음쪽을요청하는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34), Self.item(33)], nextCursor: "33"))
        await send(.moreRequested)
        await send(.submitted(text: "최근 1"))
        stubs.fetchRecentItems.respondToLatest(TerminalFixture.recent([Self.item(34)], nextCursor: "34"))
        await runCurrent()

        // when
        await send(.moreRequested)

        // then
        #expect(stubs.fetchRecentItems.received.last == Self.recentCall(1, cursor: "34"))
    }

    @Test func 최근을다시쳐새목록이왔을때_앞목록의다음쪽이늦게오면_그쪽을버리는지() async {
        // given
        let first = [Self.item(34), Self.item(33)]
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(first, nextCursor: "33"))
        await send(.moreRequested)
        await send(.submitted(text: "최근 1"))
        stubs.fetchRecentItems.respondToLatest(TerminalFixture.recent([Self.item(34)], nextCursor: "34"))
        await runCurrent()

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(32)]))

        // then
        #expect(state.lines == [
            .prompt(text: "최근 2"),
            .recentList(items: first, hasMore: false),
            .prompt(text: "최근 1"),
            .recentList(items: [Self.item(34)], hasMore: true),
        ])
    }

    @Test func 다음쪽을기다릴때_세션이만료됐다고오면_만료를한번알리는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근 2"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34), Self.item(33)], nextCursor: "33"))
        await send(.moreRequested)

        // when
        await fixture.respond(\.fetchRecentItems, .sessionExpired)

        // then
        #expect(listener.expiredInputs.count == 1)
    }

    // MARK: 처리 중 자료 폴링(ARC-005 규칙 10)

    @Test func 목록에처리중자료가있을때_목록을그리면_상태줄에처리중건수를세는지() async {
        // given
        let items = [Self.item(34, status: .received, summary: nil), Self.item(33, status: .processing, summary: nil), Self.item(32)]
        await attachLoaded()
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(items))

        // then
        #expect(state.processingCount == 2)
    }

    @Test func 목록에처리중자료가있을때_2초가지나면_그번호들의상태를묻는지() async {
        // given
        let items = [Self.item(34, status: .received, summary: nil), Self.item(33, status: .processing, summary: nil), Self.item(32)]
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent(items))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(1))
        let countBeforeTwoSeconds = stubs.requestCount
        await stubs.pollTimer.advance(by: .seconds(1))

        // then
        #expect(countBeforeTwoSeconds == requestCount)
        #expect(stubs.fetchItemStatuses.received == [[34, 33]])
    }

    @Test func 상태를기다릴때_처리가끝난자료가오면_그자리의자료를바꾸고처리중건수를줄이는지() async {
        // given
        let waiting = Self.item(34, status: .received, summary: nil)
        let done = Self.item(34, status: .ready, summary: "끝난 요약")
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([waiting, Self.item(33)]))
        await stubs.pollTimer.advance(by: .seconds(2))

        // when
        await fixture.respond(\.fetchItemStatuses, .found(items: [done], missing: []))

        // then
        #expect(state.lines == [.prompt(text: "최근"), .recentList(items: [done, Self.item(33)], hasMore: false)])
        #expect(state.processingCount == 0)
    }

    @Test func 저장한줄과목록에같은자료가있을때_처리가끝나면_두줄을모두바꾸는지() async {
        // given
        let waiting = Self.item(35, status: .received, summary: nil)
        let done = Self.item(35, status: .ready, summary: "끝난 요약")
        await attachLoaded()
        await send(.pasted(text: "https://example.com/a"))
        await fixture.respond(\.saveItem, .saved(waiting))
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([waiting]))
        await stubs.pollTimer.advance(by: .seconds(2))

        // when
        await fixture.respond(\.fetchItemStatuses, .found(items: [done], missing: []))

        // then
        #expect(state.lines == [
            .prompt(text: "담기 https://example.com/a"), .saved(item: done),
            .prompt(text: "최근"), .recentList(items: [done], hasMore: false),
        ])
        #expect(state.processingCount == 0)
    }

    @Test func 처리중자료가남았을때_2초가또지나면_남은번호만다시묻는지() async {
        // given
        let first = Self.item(34, status: .received, summary: nil)
        let second = Self.item(33, status: .processing, summary: nil)
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([first, second]))
        await stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .found(items: [Self.item(34), second], missing: []))

        // when
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(stubs.fetchItemStatuses.received == [[34, 33], [33]])
    }

    @Test func 처리중자료가모두끝났을때_2초가또지나도_상태를더묻지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .found(items: [Self.item(34)], missing: []))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(10))

        // then
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 상태를기다릴때_없는번호라고오면_그자료는더묻지않고처리중건수에서빼는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .found(items: [], missing: [34]))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(10))

        // then
        #expect(state.processingCount == 0)
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 상태를기다릴때_응답이없으면_줄을찍지않고2초뒤다시묻는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await stubs.pollTimer.advance(by: .seconds(2))
        let lines = state.lines
        let requestCount = stubs.requestCount

        // when
        await fixture.respond(\.fetchItemStatuses, .failed(.timedOut))
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(state.lines == lines)
        #expect(stubs.requestCount == requestCount + 1)
        #expect(stubs.fetchItemStatuses.received == [[34], [34]])
    }

    @Test func 처리중자료를폴링할때_화면이떨어지면_상태를더묻지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        let requestCount = stubs.requestCount

        // when
        await fixture.detach()
        await stubs.pollTimer.advance(by: .seconds(10))

        // then
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 저장한자료가처리중일때_2초가지나면_목록없이도그번호의상태를묻는지() async {
        // given
        let waiting = Self.item(35, status: .received, summary: nil)
        await attachLoaded()
        await send(.pasted(text: "https://example.com/a"))
        await fixture.respond(\.saveItem, .saved(waiting))

        // when
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(stubs.fetchItemStatuses.received == [[35]])
    }

    @Test func 상태를기다릴때_세션이만료됐다고오면_만료를알리고더묻지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .sessionExpired)
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(2))
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(listener.expiredInputs.count == 1)
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 상태를기다릴때_인증이거절되면_같은요청을되풀이하지않는지() async {
        // given: 세션 만료가 아닌 401(api/openapi.yaml `unauthorized`)
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await stubs.pollTimer.advance(by: .seconds(2))
        await fixture.respond(\.fetchItemStatuses, .unauthorized)
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(2))
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(stubs.requestCount == requestCount)
        #expect(listener.expiredInputs.isEmpty)
    }

    @Test func 연결이끊겨폴링을쉬었을때_다시연결되고2초가지나면_상태를다시묻는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        stubs.reachability.checkResult = true
        await stubs.pollTimer.advance(by: .seconds(5))

        // when
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(stubs.fetchItemStatuses.received == [[34]])
    }

    // MARK: 연결 끊김과 다시 연결(COM-010)

    @Test func 명령을기다릴때_네트워크오류가나면_상태줄에연결끊김을두는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))

        // when
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))

        // then
        #expect(state.isOffline)
    }

    @Test(arguments: [CommandFailure.timedOut, .serverError])
    func 명령을기다릴때_응답없음이나서버오류면_연결끊김을두지않는지(reason: CommandFailure) async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, .failed(reason))

        // then
        #expect(!state.isOffline)
    }

    @Test func 연결이끊겼을때_5초가지나면_서버가답하는지확인하는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(4))
        let countBeforeFiveSeconds = stubs.requestCount
        await stubs.pollTimer.advance(by: .seconds(1))

        // then
        #expect(countBeforeFiveSeconds == requestCount)
        #expect(stubs.reachability.checkCount == 1)
    }

    @Test func 서버가답하는지기다릴때_답이오면_연결됨을한줄찍고연결끊김을빼는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        await stubs.pollTimer.advance(by: .seconds(5))

        // when
        stubs.reachability.signal(true)

        // then
        #expect(!state.isOffline)
        #expect(state.lines == [
            .prompt(text: "최근"),
            .commandFailed(command: .recent, reason: .disconnected, retry: "최근"),
            .reconnected,
        ])
    }

    @Test func 서버가답하는지기다릴때_또닿지못하면_5초뒤다시묻는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        stubs.reachability.checkResult = false
        await stubs.pollTimer.advance(by: .seconds(5))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(5))

        // then
        #expect(state.isOffline)
        #expect(stubs.requestCount == requestCount + 1)
        #expect(stubs.reachability.checkCount == 2)
    }

    @Test func 다시연결됐을때_시간이더지나도_서버가답하는지더확인하지않고끊긴동안친명령을다시하지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        stubs.reachability.checkResult = true
        await stubs.pollTimer.advance(by: .seconds(5))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(30))

        // then
        #expect(stubs.requestCount == requestCount)
    }

    @Test func 연결이끊겼을때_사용자가친명령이서버에닿으면_연결됨을찍고결과를그리는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        await send(.submitted(text: "최근"))

        // when
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34)]))

        // then
        #expect(!state.isOffline)
        #expect(Array(state.lines.suffix(3)) == [
            .prompt(text: "최근"), .reconnected, .recentList(items: [Self.item(34)], hasMore: false),
        ])
    }

    @Test func 연결이끊긴채처리중자료가있을때_2초가지나면_상태를묻지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "최근"))
        await fixture.respond(\.fetchRecentItems, TerminalFixture.recent([Self.item(34, status: .received, summary: nil)]))
        await send(.submitted(text: "최근"))
        await fixture.disconnect(\.fetchRecentItems, .failed(.disconnected))
        let requestCount = stubs.requestCount

        // when
        await stubs.pollTimer.advance(by: .seconds(2))

        // then
        #expect(stubs.requestCount == requestCount)
    }
}
