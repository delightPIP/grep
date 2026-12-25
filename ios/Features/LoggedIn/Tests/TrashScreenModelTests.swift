import FeatureLoggedInAdapter
import FeatureLoggedInUI
import Foundation
import ItemDomain
import Testing

// `ItemDomain`에도 같은 이름이 있다. 여기 대역은 어댑터 계약(`TrashClient`)을 구현한다.
private typealias TrashPageOutcome = FeatureLoggedInAdapter.TrashPageOutcome
private typealias TrashEmptyOutcome = FeatureLoggedInAdapter.TrashEmptyOutcome

/// 설정 › 휴지통 화면(#97, ARC-008 규칙 5·6·10·11).
@MainActor
struct TrashScreenModelTests {
    @Test func 휴지통을열었을때_불러오면_건수와남은날을보이는지() async {
        // given
        let client = StubTrashClient(pages: [
            .page(
                total: 2,
                entries: [
                    entry(number: 29, title: "주간 업무 메모.md", source: "md", daysLeft: 30),
                    entry(number: 31, title: "겨울 카피 아이디어", source: nil, daysLeft: 2, kind: .text),
                ],
                nextCursor: nil
            ),
        ])
        let model = TrashScreenModel(client: client)

        // when
        await model.refresh()

        // then
        #expect(model.presentation.countText == "2건")
        #expect(model.presentation.rows == [
            TrashRowPresentation(number: 29, title: "주간 업무 메모.md", meta: "md · 30일 남음"),
            TrashRowPresentation(number: 31, title: "겨울 카피 아이디어", meta: "2일 남음"),
        ])
    }

    @Test func 다음쪽이남았을때_더보기를누르면_중복없이이어붙이는지() async {
        // given
        let client = StubTrashClient(pages: [
            .page(total: 3, entries: [entry(number: 3), entry(number: 2)], nextCursor: "c2"),
            .page(total: 3, entries: [entry(number: 2), entry(number: 1)], nextCursor: nil),
        ])
        let model = TrashScreenModel(client: client, pageLimit: 2)

        // when
        await model.refresh()
        let headerBeforeMore = model.presentation.countText
        await model.loadMore()

        // then
        #expect(headerBeforeMore == "3건 중 2건")
        #expect(client.requestedCursors == [nil, "c2"])
        #expect(model.presentation.rows.map(\.number) == [3, 2, 1])
        #expect(!model.presentation.hasMore)
    }

    @Test func 휴지통에자료가있을때_되살리기를누르면_그행을빼고되살림건수를알리는지() async {
        // given
        let client = StubTrashClient(
            pages: [.page(total: 2, entries: [entry(number: 29), entry(number: 21)], nextCursor: nil)],
            restoreOutcome: .restored(numbers: [29])
        )
        let model = TrashScreenModel(client: client)
        await model.refresh()

        // when
        await model.revive(number: 29)

        // then
        #expect(client.restoredNumbers == [[29]])
        #expect(model.presentation.rows.map(\.number) == [21])
        #expect(model.presentation.countText == "1건")
        #expect(model.presentation.notice == TrashNotice(tone: .ok, boldPrefix: "되살림 1건"))
    }

    @Test func 휴지통에자료가있을때_되살리면_자료건수를다시받게알리는지() async {
        // given: U12-B-06
        let client = StubTrashClient(
            pages: [.page(total: 1, entries: [entry(number: 29)], nextCursor: nil)],
            restoreOutcome: .restored(numbers: [29])
        )
        var restoredCount = 0
        let model = TrashScreenModel(client: client, onRestored: { restoredCount += 1 })
        await model.refresh()

        // when
        await model.revive(number: 29)

        // then
        #expect(restoredCount == 1)
    }

    @Test func 번호가이미영구삭제됐을때_되살리면_없는번호를알리고행을빼는지() async {
        // given
        let client = StubTrashClient(
            pages: [.page(total: 1, entries: [entry(number: 21)], nextCursor: nil)],
            restoreOutcome: .notFound(numbers: [21])
        )
        let model = TrashScreenModel(client: client)
        await model.refresh()

        // when
        await model.revive(number: 21)

        // then
        #expect(model.presentation.notice == TrashNotice(tone: .error, boldPrefix: "없는 번호:", body: " 21"))
        #expect(model.presentation.rows.isEmpty)
        #expect(model.presentation.isEmpty)
    }

    @Test func 연결이끊겼을때_되살리면_행을남기고실패이유를알리는지() async {
        // given
        let client = StubTrashClient(
            pages: [.page(total: 1, entries: [entry(number: 21)], nextCursor: nil)],
            restoreOutcome: .failed(.disconnected)
        )
        let model = TrashScreenModel(client: client)
        await model.refresh()

        // when
        await model.revive(number: 21)

        // then
        #expect(model.presentation.rows.map(\.number) == [21])
        #expect(model.presentation.notice == TrashNotice(tone: .error, boldPrefix: "되살리기 안 됨:", body: " 연결 끊김"))
        #expect(!model.presentation.isBusy)
    }

    @Test func 휴지통에자료가있을때_비우기를확인하면_목록을비우고영구삭제건수를알리는지() async {
        // given
        let client = StubTrashClient(
            pages: [.page(total: 3, entries: [entry(number: 3), entry(number: 2), entry(number: 1)], nextCursor: nil)],
            emptyOutcome: .emptied(count: 3)
        )
        let model = TrashScreenModel(client: client)
        await model.refresh()
        let confirmTitle = model.presentation.emptyConfirmTitle

        // when
        await model.empty()

        // then
        #expect(confirmTitle == "비우기? 3건 (되돌릴 수 없음)")
        #expect(client.emptyCallCount == 1)
        #expect(model.presentation.rows.isEmpty)
        #expect(model.presentation.isEmpty)
        #expect(model.presentation.notice == TrashNotice(tone: .ok, boldPrefix: "비움", body: "  3건 영구 삭제"))
    }

    @Test func 로그인이만료됐을때_불러오면_만료를알리는지() async {
        // given
        let client = StubTrashClient(pages: [.sessionExpired])
        var expired = false
        let model = TrashScreenModel(client: client, onSessionExpired: { expired = true })

        // when
        await model.refresh()

        // then
        #expect(expired)
    }

    @Test func 서버가응답하지않을때_불러오면_실패이유를알리는지() async {
        // given
        let client = StubTrashClient(pages: [.failed(.timedOut)])
        let model = TrashScreenModel(client: client)

        // when
        await model.refresh()

        // then
        #expect(model.presentation.notice == TrashNotice(tone: .error, boldPrefix: "휴지통 안 됨:", body: " 응답 없음"))
        #expect(model.presentation.total == nil)
    }

    @Test func 더보기가진행중일때_비우기가끝나면_늦은응답이빈목록을덮지않는지() async {
        // given
        let client = GatedTrashClient(firstPage: .page(total: 3, entries: [entry(number: 3), entry(number: 2)], nextCursor: "c2"))
        let model = TrashScreenModel(client: client, pageLimit: 2)
        await model.refresh()
        let loadingMore = Task { await model.loadMore() }
        await client.waitUntilGated()

        // when
        await model.empty()
        client.release(.page(total: 3, entries: [entry(number: 1)], nextCursor: nil))
        await loadingMore.value

        // then
        #expect(model.presentation.rows.isEmpty)
        #expect(model.presentation.total == 0)
    }
}

private func entry(
    number: Int,
    title: String = "자료",
    source: String? = nil,
    daysLeft: Int = 30,
    kind: ItemKind = .file
) -> TrashListEntry {
    TrashListEntry(
        item: ItemSummary(
            number: number,
            kind: kind,
            title: title,
            source: source,
            status: .ready,
            tags: [],
            savedAt: "2026-11-20T01:00:00Z"
        ),
        daysLeft: daysLeft
    )
}

@MainActor
private final class StubTrashClient: TrashClient {
    private var pages: [TrashPageOutcome]
    private let restoreOutcome: TrashRestoreOutcome
    private let emptyOutcome: TrashEmptyOutcome
    private(set) var requestedCursors: [String?] = []
    private(set) var restoredNumbers: [[Int]] = []
    private(set) var emptyCallCount = 0

    init(
        pages: [TrashPageOutcome],
        restoreOutcome: TrashRestoreOutcome = .restored(numbers: []),
        emptyOutcome: TrashEmptyOutcome = .emptied(count: 0)
    ) {
        self.pages = pages
        self.restoreOutcome = restoreOutcome
        self.emptyOutcome = emptyOutcome
    }

    func loadPage(limit: Int, cursor: String?) async -> TrashPageOutcome {
        requestedCursors.append(cursor)
        return pages.isEmpty ? .cancelled : pages.removeFirst()
    }

    func restore(numbers: [Int]) async -> TrashRestoreOutcome {
        restoredNumbers.append(numbers)
        return restoreOutcome
    }

    func empty() async -> TrashEmptyOutcome {
        emptyCallCount += 1
        return emptyOutcome
    }
}

/// 처음 쪽은 바로 주고, 다음 쪽은 `release`할 때까지 붙잡는다.
@MainActor
private final class GatedTrashClient: TrashClient {
    private var firstPage: TrashPageOutcome?
    private var gate: CheckedContinuation<TrashPageOutcome, Never>?
    private var gatedWaiter: CheckedContinuation<Void, Never>?

    init(firstPage: TrashPageOutcome) {
        self.firstPage = firstPage
    }

    func loadPage(limit: Int, cursor: String?) async -> TrashPageOutcome {
        if let page = firstPage {
            firstPage = nil
            return page
        }
        return await withCheckedContinuation { continuation in
            gate = continuation
            gatedWaiter?.resume()
            gatedWaiter = nil
        }
    }

    func waitUntilGated() async {
        guard gate == nil else { return }
        await withCheckedContinuation { gatedWaiter = $0 }
    }

    func release(_ page: TrashPageOutcome) {
        gate?.resume(returning: page)
        gate = nil
    }

    func restore(numbers: [Int]) async -> TrashRestoreOutcome { .restored(numbers: numbers) }

    func empty() async -> TrashEmptyOutcome { .emptied(count: 2) }
}
