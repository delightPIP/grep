import ItemDomain
import ItemTesting
import Testing

/// 자세히 보기·고치기·휴지통·공유 실패 UseCase(ARC-002·004·008·011, MOB-003 규칙 6).
@MainActor
struct ItemUseCaseTests {
    private static let entry = TrashEntry(
        item: ItemSummary(
            number: 7, kind: .link, title: "자료 7", source: "example.com", status: .ready, tags: [],
            savedAt: "2026-11-27T10:00:00+09:00"
        ),
        trashedAt: "2026-11-27T01:00:00Z", daysLeft: 30
    )

    private let items = FakeItemRepository(detailOutcome: .notFound(numbers: [7]), reviseOutcome: .notFound)
    private let trash = FakeTrashRepository()

    @Test func 번호를줄때_자세히보면_그번호를묻고결과를돌려주는지() async {
        // given
        let sut = FetchItemDetailUseCaseImpl(repository: items)

        // when
        let outcome = await sut.execute(number: 7)

        // then
        #expect(outcome == .notFound(numbers: [7]))
        #expect(items.detailNumbers == [7])
    }

    @Test func 바꾼칸만있을때_고치면_바꾼칸만넘기는지() async {
        // given
        let sut = ReviseItemUseCaseImpl(repository: items)

        // when
        let outcome = await sut.execute(number: 7, title: "새 제목", summary: nil, removeTags: ["swift"])

        // then
        #expect(outcome == .notFound)
        #expect(items.revisions == [.init(number: 7, title: "새 제목", summary: nil, removeTags: ["swift"])])
    }

    @Test func 번호를줄때_버리고되살리면_각각그번호를넘기는지() async {
        // given
        trash.moveOutcome = .notFound(numbers: [8])

        // when
        let trashed = await TrashItemsUseCaseImpl(repository: trash).execute(numbers: [7, 8])
        let restored = await RestoreItemsUseCaseImpl(repository: trash).execute(numbers: [8])

        // then
        #expect(trashed == .notFound(numbers: [8]))
        #expect(restored == .notFound(numbers: [8]))
        #expect(trash.trashedNumbers == [[7, 8]])
        #expect(trash.restoredNumbers == [[8]])
    }

    @Test func 휴지통에자료가있을때_한쪽을받으면_쪽크기와커서를넘기는지() async {
        // given
        trash.pageOutcome = .page(total: 1, items: [Self.entry], nextCursor: nil)
        let sut = FetchTrashUseCaseImpl(repository: trash)

        // when
        let outcome = await sut.execute(limit: 20, cursor: "c1")

        // then
        #expect(outcome == .page(total: 1, items: [Self.entry], nextCursor: nil))
        #expect(trash.pageRequests.map(\.limit) == [20])
        #expect(trash.pageRequests.map(\.cursor) == ["c1"])
    }

    @Test func 휴지통을비우면_지운건수를돌려주는지() async {
        // given
        trash.emptyOutcome = .emptied(count: 3)

        // when
        let outcome = await EmptyTrashUseCaseImpl(repository: trash).execute()

        // then
        #expect(outcome == .emptied(count: 3))
    }

    @Test func 공유실패가쌓였을때_가져가면_한번만돌려주는지() async {
        // given
        let notice = ShareFailureNotice(name: "a.pdf", reason: .timedOut)
        let sut = TakeShareFailuresUseCaseImpl(source: FakeShareFailureSource(notices: [notice]))

        // when
        let first = await sut.execute()
        let second = await sut.execute()

        // then
        #expect(first == [notice])
        #expect(second.isEmpty)
    }
}
