import CommonData
import CommonDomain
import ItemDomain
import ItemTesting
import Testing

@testable import ItemData

/// 자료·휴지통·가져오기·샘플 DataSource → 도메인 결과(ARC-001 규칙 10, ARC-008, ARC-010, #127).
@MainActor
struct ItemRepositoryImplTests {
    private nonisolated static let item = ItemSummaryDTO(number: 5, kind: .link, title: "자료 5", status: .ready, savedAt: "2026-11-27T10:00:00+09:00")

    private static func status(_ state: String) -> ImportStatusDTO {
        ImportStatusDTO(
            id: "imp-1", state: state, total: 9, done: 8, saved: 4, skipped: 2, failed: 1, overLimit: 1, failedUrls: ["https://a.test"]
        )
    }

    // MARK: 자료

    @Test func 자료가없을때_자세히보면_친번호를없는번호로돌려주는지() async {
        // given
        let remote = FakeItemRemoteDataSource()
        remote.details.answer = { _ in .failure(.rejected(.notFound, ErrorDTO())) }

        // when
        let outcome = await ItemRepositoryImpl(remote: remote).detail(number: 7)

        // then
        #expect(outcome == .notFound(numbers: [7]))
        #expect(remote.details.received == [7])
    }

    @Test func 고칠칸이하나일때_고치면_나머지칸을비워보내고고친자료를돌려주는지() async {
        // given
        let remote = FakeItemRemoteDataSource()
        remote.revisions.answer = { _ in .success(Self.item) }

        // when
        let outcome = await ItemRepositoryImpl(remote: remote).revise(number: 5, title: "새 제목", summary: nil, removeTags: nil)

        // then
        #expect(outcome == .revised(Self.item.toDomain()))
        #expect(remote.revisions.received.map(\.number) == [5])
        #expect(remote.revisions.received.map(\.body) == [ItemRevisionDTO(title: "새 제목", summary: nil, removeTags: nil)])
    }

    // MARK: 휴지통

    @Test(arguments: [
        (ErrorDTO(numbers: [9]), TrashMoveOutcome.notFound(numbers: [9])),
        (ErrorDTO(numbers: []), .failed(.serverError)),
        (ErrorDTO(), .failed(.serverError)),
    ])
    func 없는번호로답할때_버리거나되살리면_번호가있을때만없음인지(body: ErrorDTO, expected: TrashMoveOutcome) async {
        // given
        let remote = FakeTrashRemoteDataSource()
        remote.trashes.answer = { _ in .failure(.rejected(.notFound, body)) }
        remote.restores.answer = { _ in .failure(.rejected(.notFound, body)) }
        let repository = TrashRepositoryImpl(remote: remote)

        // when
        let trashed = await repository.trash(numbers: [9])
        let restored = await repository.restore(numbers: [9])

        // then
        #expect(trashed == expected)
        #expect(restored == expected)
    }

    @Test func 휴지통에자료가있을때_한쪽을받으면_남은날과다음쪽을옮기는지() async {
        // given
        let remote = FakeTrashRemoteDataSource()
        let entry = TrashPageDTO.Entry(item: Self.item, trashedAt: "2026-11-28T10:00:00+09:00", daysLeft: 30)
        remote.pages.answer = { _ in .success(TrashPageDTO(items: [entry], total: 21, nextCursor: "c2")) }

        // when
        let outcome = await TrashRepositoryImpl(remote: remote).list(limit: 20, cursor: nil)

        // then
        #expect(outcome == .page(
            total: 21,
            items: [TrashEntry(item: Self.item.toDomain(), trashedAt: "2026-11-28T10:00:00+09:00", daysLeft: 30)],
            nextCursor: "c2"
        ))
    }

    // MARK: 가져오기와 샘플

    @Test(arguments: [("running", false), ("finished", true)])
    func 가져오는중일때_진행을받으면_끝났는지와건수를옮기는지(state: String, isFinished: Bool) async {
        // given
        let remote = FakeImportRemoteDataSource()
        let status = Self.status(state)
        remote.statuses.answer = { _ in .success(status) }

        // when
        let outcome = await ImportRepositoryImpl(remote: remote).status(id: "imp-1")

        // then
        #expect(outcome == .status(ImportStatus(
            id: "imp-1", isFinished: isFinished, total: 9, done: 8, saved: 4, skipped: 2, failed: 1, overLimit: 1,
            failedUrls: ["https://a.test"]
        )))
    }

    @Test(arguments: [
        (RemoteDataSourceError.rejected(.tooLarge, ErrorDTO(code: "import_too_large", bytes: 9)), ImportOutcome.tooLarge(bytes: 9)),
        (.rejected(.tooLarge, ErrorDTO(code: "import_too_large")), .failed(.serverError)),
        (.rejected(.notFound, ErrorDTO()), .notFound),
        (.sessionExpired, .sessionExpired),
    ])
    func 가져오기를거절할때_시작하면_크기초과와없음을나누는지(error: RemoteDataSourceError, expected: ImportOutcome) async {
        // given
        let remote = FakeImportRemoteDataSource()
        remote.starts.answer = { _ in .failure(error) }

        // when
        let outcome = await ImportRepositoryImpl(remote: remote).start(html: "<a>")

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [true, false])
    func 샘플을저장할때_번호범위를받으면_새로만들었는지를함께돌려주는지(isNew: Bool) async {
        // given
        let remote = FakeSampleRemoteDataSource()
        remote.saves.answer = { _ in .success(CreatedDTO(body: SampleRangeDTO(firstNumber: 1, lastNumber: 8), isNew: isNew)) }

        // when
        let outcome = await SampleRepositoryImpl(remote: remote).save()

        // then
        #expect(outcome == .saved(firstNumber: 1, lastNumber: 8, created: isNew))
    }
}
