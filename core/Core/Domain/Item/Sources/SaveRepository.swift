import GrepDomain

/// 자료 저장(ARC-005, COM-004). 한 건, 또는 여러 건을 하나씩.
@MainActor
public protocol SaveRepository: AnyObject {
    /// 같은 [idempotencyKey]로 다시 보내면 서버가 두 번 만들지 않는다.
    func save(_ request: SaveRequest, idempotencyKey: String, accessToken: String) async -> SaveOutcome

    /// 한 건이 실패해도 나머지는 저장한다. [each]는 건마다 (몇 번째, 결과)를 받고, false면 남은 것을 저장하지 않는다.
    /// 세션이 끝난 건은 [each]에 넘기지 않고 `sessionExpired`로 끝낸다.
    func save(
        _ items: [SaveBatchItem],
        accessToken: String,
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome
}
