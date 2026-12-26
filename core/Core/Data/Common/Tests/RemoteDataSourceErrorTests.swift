import CommonData
import CommonDomain
import Testing

/// 어느 요청에나 있는 실패를 도메인 결과로 바꾸는 규칙(COM-010, ACC-001 규칙 7).
struct RemoteDataSourceErrorTests {
    private enum Outcome: Equatable {
        case expired
        case cancelled
        case failed(CommandFailure)
    }

    private static let cases: [(RemoteDataSourceError, Outcome)] = [
        (.cancelled, .cancelled),
        (.loginUnavailable, .expired),
        (.sessionExpired, .expired),
        (.unreachable, .failed(.disconnected)),
        (.timedOut, .failed(.timedOut)),
        (.rejected(.notFound, ErrorDTO()), .failed(.serverError)),
        (.invalidResponse, .failed(.serverError)),
    ]

    @Test(arguments: cases)
    private func 원격오류일때_결과로바꾸면_만료취소실패이유로나누는지(error: RemoteDataSourceError, expected: Outcome) {
        // given, when
        let outcome = error.outcome(expired: Outcome.expired, cancelled: .cancelled) { .failed($0) }

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: cases)
    private func 원격오류일때_화면칸결과로바꾸면_실패이유를합치는지(error: RemoteDataSourceError, expected: Outcome) {
        // given, when
        let outcome: FetchOutcome<Int> = error.fetchOutcome()

        // then
        switch expected {
        case .expired: #expect(outcome == .sessionExpired)
        case .cancelled: #expect(outcome == .cancelled)
        case .failed: #expect(outcome == .failed)
        }
    }
}
