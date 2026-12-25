import FeatureLoggedInAdapter
import ItemDomain
import ItemTesting
import Testing

/// 휴지통 화면의 서버 포트를 core UseCase로 채우는 `HTTPTrashClient`(ARC-008 규칙 11).
@MainActor
struct HTTPTrashClientTests {
    private let fetchTrash = FetchTrashUseCaseStub()
    private let restoreItems = RestoreItemsUseCaseStub()
    private let emptyTrash = EmptyTrashUseCaseStub()

    private var client: HTTPTrashClient {
        HTTPTrashClient(fetchTrash: fetchTrash, restoreItems: restoreItems, emptyTrash: emptyTrash)
    }

    @Test func 휴지통에자료가있을때_한쪽을부르면_남은날과다음쪽을화면값으로바꾸는지() async {
        // given
        let item = ItemSummary(
            number: 29, kind: .file, title: "주간 업무 메모.md", source: "md", status: .ready, tags: [],
            savedAt: "2026-11-20T01:00:00Z"
        )
        fetchTrash.outcome = .page(total: 3, items: [TrashEntry(item: item, trashedAt: "2026-11-21T01:00:00Z", daysLeft: 12)], nextCursor: "c2")

        // when
        let outcome = await client.loadPage(limit: 20, cursor: "c1")

        // then
        #expect(outcome == .page(total: 3, entries: [TrashListEntry(item: item, daysLeft: 12)], nextCursor: "c2"))
        #expect(fetchTrash.received == [FetchTrashCall(limit: 20, cursor: "c1")])
    }

    @Test(arguments: [
        (ItemDomain.TrashMoveOutcome.moved([ItemRef(number: 29, title: "a")]), TrashRestoreOutcome.restored(numbers: [29])),
        (.notFound(numbers: [29]), .notFound(numbers: [29])),
        (.sessionExpired, .sessionExpired),
        (.failed(.disconnected), .failed(.disconnected)),
        (.cancelled, .cancelled),
    ])
    func 되살리기를부를때_답이오면_화면결과로바꾸는지(moved: ItemDomain.TrashMoveOutcome, expected: TrashRestoreOutcome) async {
        // given
        restoreItems.outcome = moved

        // when
        let outcome = await client.restore(numbers: [29])

        // then
        #expect(outcome == expected)
        #expect(restoreItems.received == [[29]])
    }

    @Test(arguments: [
        (ItemDomain.TrashEmptyOutcome.emptied(count: 2), FeatureLoggedInAdapter.TrashEmptyOutcome.emptied(count: 2)),
        (.sessionExpired, .sessionExpired),
        (.failed(.timedOut), .failed(.timedOut)),
        (.cancelled, .cancelled),
    ])
    func 휴지통비우기를부를때_답이오면_화면결과로바꾸는지(
        emptied: ItemDomain.TrashEmptyOutcome, expected: FeatureLoggedInAdapter.TrashEmptyOutcome
    ) async {
        // given
        emptyTrash.outcome = emptied

        // when
        let outcome = await client.empty()

        // then
        #expect(outcome == expected)
    }
}
