import CommonDomain

/// 보관함 목록 한 쪽을 받는다(ARC-007). `period`는 터미널 시점 낱말이고 nil이면 걸지 않는다.
@MainActor
public protocol FetchArchivePageUseCase {
    func execute(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage>
}

public struct FetchArchivePageUseCaseImpl: FetchArchivePageUseCase {
    private let repository: any ArchiveRepository

    public init(repository: any ArchiveRepository) {
        self.repository = repository
    }

    public func execute(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage> {
        await repository.page(filter: filter, period: period, cursor: cursor)
    }
}
