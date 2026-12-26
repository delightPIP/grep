/// 여러 건을 하나씩 저장한다(DSK-002, COM-004 규칙 3·8). 한 건이 실패해도 나머지는 저장한다.
@MainActor
public protocol SaveItemsUseCase {
    /// [each]는 건마다 (몇 번째, 결과)를 받고, false면 남은 것을 저장하지 않는다.
    /// 세션이 끝난 건은 [each]에 넘기지 않고 `sessionExpired`로 끝낸다.
    func execute(
        _ items: [SaveBatchItem], each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome
}

public struct SaveItemsUseCaseImpl: SaveItemsUseCase {
    private let repository: any SaveRepository

    public init(repository: any SaveRepository) {
        self.repository = repository
    }

    public func execute(
        _ items: [SaveBatchItem], each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        await repository.save(items, each: each)
    }
}
