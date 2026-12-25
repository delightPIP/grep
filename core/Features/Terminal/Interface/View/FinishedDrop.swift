import GrepDomain

/// 두더지 창이 넘긴 것(`relayedDrop`·`relayedPaste`)을 다 저장한 결과(DSK-002, #336).
/// 빠른 창 웹이 [id]로 기다리던 두더지 창에 [result]를 보낸다. [result]가 nil이면 로그인이 없거나 끝났다.
public struct FinishedDrop: Equatable, Sendable {
    /// 터미널 상태에 남기는 최근 결과 수. 받는 쪽이 놓치지 않을 만큼만 둔다.
    public static let kept = 4

    public let id: String
    public let result: SaveTally?

    public init(id: String, result: SaveTally?) {
        self.id = id
        self.result = result
    }
}
