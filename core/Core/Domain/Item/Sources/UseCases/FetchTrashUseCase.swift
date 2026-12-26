/// 휴지통 목록 한 쪽을 받는다(ARC-008). `cursor`는 앞 응답의 `nextCursor`다.
@MainActor
public protocol FetchTrashUseCase {
    func execute(limit: Int, cursor: String?) async -> TrashPageOutcome
}

public struct FetchTrashUseCaseImpl: FetchTrashUseCase {
    private let repository: any TrashRepository

    public init(repository: any TrashRepository) {
        self.repository = repository
    }

    public func execute(limit: Int, cursor: String?) async -> TrashPageOutcome {
        await repository.list(limit: limit, cursor: cursor)
    }
}
