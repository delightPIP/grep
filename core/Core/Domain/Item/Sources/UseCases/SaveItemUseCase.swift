/// 링크·글·올린 파일 한 건을 저장한다(ARC-005). 같은 [idempotencyKey]로 다시 보내면 두 번 만들지 않는다.
@MainActor
public protocol SaveItemUseCase {
    func execute(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome
}

public struct SaveItemUseCaseImpl: SaveItemUseCase {
    private let repository: any SaveRepository

    public init(repository: any SaveRepository) {
        self.repository = repository
    }

    public func execute(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome {
        await repository.save(request, idempotencyKey: idempotencyKey)
    }
}
