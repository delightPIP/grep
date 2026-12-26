import CommonDomain

/// 보관함의 자동 묶음을 받는다(ARC-007). 0건은 빠져 있다.
@MainActor
public protocol FetchAutoGroupsUseCase {
    func execute() async -> FetchOutcome<[AutoGroupEntry]>
}

public struct FetchAutoGroupsUseCaseImpl: FetchAutoGroupsUseCase {
    private let repository: any ArchiveRepository

    public init(repository: any ArchiveRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<[AutoGroupEntry]> {
        await repository.autoGroups()
    }
}
