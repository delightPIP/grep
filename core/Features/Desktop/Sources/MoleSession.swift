/// 두더지 상태를 쥐고 `MoleLogic`에 소식을 넘긴다. 저장소도 통신도 모른다. 저장은 플랫폼이 [MoleOutput]의 할 일로 한다(ADR-0032).
@MainActor
public final class MoleSession {
    public private(set) var state = MoleState()

    private let logic: MoleLogic

    public init(logic: MoleLogic = MoleLogic()) {
        self.logic = logic
    }

    /// 소식을 처리하고 지금 카드와 플랫폼이 할 일을 돌려준다.
    @discardableResult
    public func send(_ event: MoleEvent) -> MoleOutput {
        let (next, effects) = logic.reduce(state, event)
        state = next
        return MoleOutput(card: next.card, effects: effects)
    }
}
