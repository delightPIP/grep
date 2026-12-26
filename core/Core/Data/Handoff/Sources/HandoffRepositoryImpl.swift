import CommonData
import HandoffDomain

/// `HandoffRepository`를 서버 자료로 채운다.
@MainActor
public final class HandoffRepositoryImpl: HandoffRepository {
    private let remote: any HandoffRemoteDataSource

    public init(remote: any HandoffRemoteDataSource) {
        self.remote = remote
    }

    public func compose(numbers: [Int]) async -> HandoffOutcome {
        await compose(HandoffRequestDTO(numbers: numbers))
    }

    public func compose(bundle: String) async -> HandoffOutcome {
        await compose(HandoffRequestDTO(bundle: bundle))
    }

    /// 실패해도 화면은 그대로 둔다(08 6절 개발 답 9).
    public func reportCopied(numbers: [Int], method: HandoffMethod) async {
        guard !numbers.isEmpty else { return }
        try? await remote.reportCopied(HandoffCopiedDTO(numbers: numbers, method: .init(method)))
    }

    private func compose(_ request: HandoffRequestDTO) async -> HandoffOutcome {
        do {
            return .composed(try await remote.compose(request).toDomain())
        } catch {
            if case .rejected(.notFound, let body) = error {
                if let numbers = body.numbers, !numbers.isEmpty { return .notFound(numbers: numbers) }
                if request.bundle != nil { return .bundleNotFound }
            }
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
