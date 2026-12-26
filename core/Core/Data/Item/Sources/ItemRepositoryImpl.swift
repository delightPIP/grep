import CommonData
import ItemDomain

/// `ItemRepository`를 서버 자료로 채운다.
@MainActor
public final class ItemRepositoryImpl: ItemRepository {
    private let remote: any ItemRemoteDataSource

    public init(remote: any ItemRemoteDataSource) {
        self.remote = remote
    }

    public func detail(number: Int) async -> ItemDetailOutcome {
        do {
            return .detail(try await remote.detail(number: number).toDomain())
        } catch {
            // 404 본문에 번호가 없어도 친 번호가 없는 번호다(ARC-001 규칙 10).
            if case .rejected(.notFound, _) = error { return .notFound(numbers: [number]) }
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }

    public func revise(
        number: Int, title: String?, summary: String?, removeTags: [String]?
    ) async -> ItemReviseOutcome {
        do {
            let revision = ItemRevisionDTO(title: title, summary: summary, removeTags: removeTags)
            return .revised(try await remote.revise(number: number, revision).toDomain())
        } catch {
            if case .rejected(.notFound, _) = error { return .notFound }
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
