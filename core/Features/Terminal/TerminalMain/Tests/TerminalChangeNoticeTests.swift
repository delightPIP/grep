import BundleDomain
import ConnectionDomain
import FeatureTerminalInterface
import ItemDomain
import SearchDomain
import Testing

@testable import FeatureTerminal

/// #168 터미널이 자료·연결이 바뀐 것을 부모에게 알린다. 보관함·설정이 다시 받을지는 부모가 정한다.
@MainActor
struct TerminalChangeNoticeTests {
    private typealias Fixture = TerminalFixture

    private let fixture = Fixture()

    @Test func 담기를쳤을때_저장되면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("담기 https://example.com")

        // when
        await fixture.respond(\.saveItem, .saved(Fixture.item(35)))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 담기를쳤을때_이미있으면_알리지않는지() async {
        // given
        await fixture.attach()
        await fixture.submit("담기 https://example.com")

        // when
        await fixture.respond(\.saveItem, .duplicate(Fixture.item(35)))

        // then
        #expect(fixture.listener.itemsChangedCount == 0)
    }

    @Test func 버리기를쳤을때_휴지통으로옮기면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("버리기 5")

        // when
        await fixture.respond(\.trashItems, .moved([ItemRef(number: 5, title: "자료 5")]))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 묶음에서뺐을때_서버가남은건수를주면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("묶음 pay 빼기 140")

        // when
        await fixture.respond(\.removeItemsFromBundle, .success(4))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 묶음을지우기로확인했을때_지워지면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("묶음 pay 지우기")
        await fixture.respond(\.fetchBundlePage, .success(BundlePage(name: "pay", total: 3, items: [], nextCursor: nil)))
        await fixture.submit("지우기")

        // when
        await fixture.respond(\.deleteBundle, .success(true))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 찾아두기를쳤을때_새로찾아두면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("찾아두기 텀블러")

        // when
        await fixture.respond(\.saveSearch, .success(SavedSearch(query: "텀블러", count: 1, already: false)))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 찾아둔검색을지우기로확인했을때_지워지면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("찾아두기 텀블러 지우기")
        await fixture.submit("지우기")

        // when
        await fixture.respond(\.deleteSavedSearch, .success(true))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 고치기로태그를뗐을때_고쳐지면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5 -#광고")
        await fixture.respond(\.fetchItemStatuses, .found(items: [Fixture.item(5, tags: ["광고"])], missing: []))

        // when
        await fixture.respond(\.reviseItem, .revised(Fixture.item(5)))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 고치기로제목을바꿨을때_고쳐지면_자료가바뀌었다고알리는지() async {
        // given
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [Fixture.item(5)], missing: []))
        await fixture.send(.reviseSubmitted(number: 5, title: "새 제목", summary: "새 요약"))

        // when
        await fixture.respond(\.reviseItem, .revised(Fixture.item(5)))

        // then
        #expect(fixture.listener.itemsChangedCount == 1)
    }

    @Test func 연결끊기를확인했을때_끊기면_연결이바뀌었다고알리는지() async {
        // given
        await fixture.attach()
        await fixture.submit("연결 끊기 1")
        await fixture.respond(\.fetchConnections, .success(ConnectionList(mcpUrl: "https://grep.example/mcp", connections: [
            ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-20T10:00:00+09:00", lastReadAt: nil),
        ])))
        await fixture.submit("끊기")

        // when
        await fixture.respond(\.endConnection, .success(EndedConnection(client: "Claude", already: false)))

        // then
        #expect(fixture.listener.connectionsChangedCount == 1)
    }
}
