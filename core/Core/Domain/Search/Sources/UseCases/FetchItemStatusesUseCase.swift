/// 번호로 자료를 다시 받는다(ARC-005 규칙 10).
@MainActor
public protocol FetchItemStatusesUseCase {
    func execute(numbers: [Int]) async -> ItemLookupOutcome
}

public struct FetchItemStatusesUseCaseImpl: FetchItemStatusesUseCase {
    private let repository: any SearchRepository

    public init(repository: any SearchRepository) {
        self.repository = repository
    }

    public func execute(numbers: [Int]) async -> ItemLookupOutcome {
        await repository.statuses(of: numbers)
    }
}
