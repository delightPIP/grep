import CommonData
import ItemDomain
import ItemTesting
import Testing

@testable import ItemData

/// 저장 DataSource → 저장 결과와 여러 건 저장의 차례(COM-004 규칙 3·8, COM-005, #336).
@MainActor
struct SaveRepositoryImplTests {
    private static let item = ItemSummaryDTO(number: 5, kind: .link, title: "자료 5", status: .ready, savedAt: "2026-11-27T10:00:00+09:00")

    private let remote = FakeSaveRemoteDataSource()
    /// 여러 건 저장이 받는, 계정에 고정한 DataSource.
    private let account = FakeSaveRemoteDataSource()
    private let keys = FakeSaveKeySource()
    private var repository: SaveRepositoryImpl { SaveRepositoryImpl(remote: remote, keys: keys) }

    init() {
        let account = account
        remote.pins.answer = { _ in .success(account) }
        account.saves.answer = { _ in .success(SaveResultDTO(result: .saved, item: Self.item)) }
        account.uploads.answer = { _ in .success(UploadSlotDTO(uploadId: "up-1", uploadUrl: "https://storage.test/up-1")) }
    }

    @Test(arguments: [
        (RemoteDataSourceError.unreachable, SaveFailure.disconnected),
        (.timedOut, .timedOut),
        (.invalidResponse, .serverError),
        (.rejected(.other, ErrorDTO()), .serverError),
        (.rejected(.tooLarge, ErrorDTO(code: "text_too_large", bytes: 3_000_000)), .textTooLarge(bytes: 3_000_000, limitMegabytes: 2)),
        (.rejected(.tooLarge, ErrorDTO(code: "too_large", fileName: "a.mp4", bytes: 30)), .tooLarge(fileName: "a.mp4", bytes: 30)),
        (.rejected(.tooLarge, ErrorDTO(code: "too_large", bytes: 30)), .serverError),
        (.rejected(.unsupportedFormat, ErrorDTO(fileExtension: "zip")), .unsupportedFormat(fileExtension: "zip")),
        (.rejected(.unsupportedFormat, ErrorDTO()), .serverError),
    ])
    func 저장에실패했을때_결과를받으면_정책의실패이유로바꾸는지(error: RemoteDataSourceError, expected: SaveFailure) async {
        // given
        remote.saves.answer = { _ in .failure(error) }

        // when
        let outcome = await repository.save(.text("메모"), idempotencyKey: "key-1")

        // then
        #expect(outcome == .failed(expected))
        #expect(remote.saves.received.map(\.idempotencyKey) == ["key-1"])
    }

    @Test func 여러건일때_저장하면_고정한계정으로만건마다다른키를붙여보내는지() async {
        // given
        let items: [SaveBatchItem] = [.save(.text("a")), .file(name: "a.pdf", size: 10) { _ in .uploaded }]

        // when
        let outcome = await repository.save(items) { _, _ in true }

        // then
        #expect(outcome == .finished(SaveTally(saved: 2)))
        #expect(remote.pins.received.count == 1)
        #expect(remote.saves.received.isEmpty)
        #expect(account.saves.received.map(\.request) == [SaveRequestDTO(.text("a")), SaveRequestDTO(.file(uploadID: "up-1"))])
        #expect(account.saves.received.map(\.idempotencyKey) == keys.issued)
        #expect(Set(keys.issued).count == 2)
    }

    @Test(arguments: [
        (RemoteDataSourceError.sessionExpired, SaveBatchOutcome.sessionExpired),
        (.loginUnavailable, .sessionExpired),
        (.cancelled, .cancelled),
    ])
    func 계정을고정하지못할때_여러건을저장하면_하나도보내지않는지(error: RemoteDataSourceError, expected: SaveBatchOutcome) async {
        // given
        remote.pins.answer = { _ in .failure(error) }

        // when
        let outcome = await repository.save([.save(.text("a"))]) { _, _ in true }

        // then
        #expect(outcome == expected)
        #expect(account.saves.received.isEmpty)
        #expect(remote.saves.received.isEmpty)
    }
}
