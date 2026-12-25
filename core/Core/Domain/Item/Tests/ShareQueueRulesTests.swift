import ItemDomain
import Testing

/// #336 3부: 공유 대기열 규칙(MOB-003 규칙 3·6, 값 다시 시도 상한 5회).
struct ShareQueueRulesTests {
    @Test(arguments: [SaveFailure.disconnected, .timedOut, .serverError])
    func 망문제나서버오류일때_다시올리는지(failure: SaveFailure) {
        // when / then
        #expect(ShareQueueRules.isRetryable(failure))
    }

    @Test(arguments: [
        SaveFailure.unsupportedFormat(fileExtension: "zip"), .tooLarge(fileName: "a.mp4", bytes: 30_000_000),
        .textTooLarge(bytes: 2_200_000, limitMegabytes: 2), .unreadable,
    ])
    func 형식이나크기거절일때_다시올리지않는지(failure: SaveFailure) {
        // when / then
        #expect(!ShareQueueRules.isRetryable(failure))
    }

    @Test func 다시시도상한은_5회인지() {
        // MOB-003 값
        #expect(ShareQueueRules.maxAttempts == 5)
    }

    @Test func 네번실패한뒤의시도가또실패하면_끝내실패로보는지() {
        // given / when / then: 다섯 번째 시도가 마지막이다
        #expect(!ShareQueueRules.isLastAttempt(previousFailures: 3))
        #expect(ShareQueueRules.isLastAttempt(previousFailures: 4))
    }
}
