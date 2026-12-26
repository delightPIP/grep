import CommonData
import CommonDomain
import HandoffDomain
import HandoffTesting
import Testing

@testable import HandoffData

/// 넘기기 DataSource → 넘기기 결과와 측정 이벤트(COM-008, #105).
@MainActor
struct HandoffRepositoryImplTests {
    private let remote = FakeHandoffRemoteDataSource()
    private var repository: HandoffRepositoryImpl { HandoffRepositoryImpl(remote: remote) }

    @Test(arguments: [
        (ErrorDTO(numbers: [9]), HandoffOutcome.notFound(numbers: [9]), HandoffOutcome.notFound(numbers: [9])),
        (ErrorDTO(), .failed(.serverError), .bundleNotFound),
    ])
    func 없다고답할때_번호나묶음을넘기면_번호없음과묶음없음을나누는지(
        body: ErrorDTO, forNumbers: HandoffOutcome, forBundle: HandoffOutcome
    ) async {
        // given
        remote.compositions.answer = { _ in .failure(.rejected(.notFound, body)) }

        // when
        let numbers = await repository.compose(numbers: [9])
        let bundle = await repository.compose(bundle: "결제")

        // then
        #expect(numbers == forNumbers)
        #expect(bundle == forBundle)
    }

    @Test func 빠진건수가오지않을때_넘길글을받으면_0건으로채우는지() async {
        // given
        remote.compositions.answer = { _ in
            .success(HandoffDTO(
                text: "글", charCount: 1, items: [.init(number: 3, title: "자료 3")], missingSummaryCount: 0, bundle: nil, removedCount: nil
            ))
        }

        // when
        let outcome = await repository.compose(numbers: [3])

        // then
        #expect(outcome == .composed(HandoffResult(
            items: [.init(number: 3, title: "자료 3")], charCount: 1, missingSummaryCount: 0, text: "글"
        )))
    }

    @Test(arguments: [([3], 1), ([], 0)])
    func 복사했을때_보고하면_넘긴자료가있을때만보내는지(numbers: [Int], expected: Int) async {
        // given
        remote.events.answer = { _ in .failure(.unreachable) }

        // when: 실패해도 결과가 없다
        await repository.reportCopied(numbers: numbers, method: .pipe)

        // then
        #expect(remote.events.received.count == expected)
    }
}
