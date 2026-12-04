/// 이미 저장한 링크 찾기(COM-003 규칙 5). 구현은 `DesktopData`가 서버에 묻는다.
@MainActor
public protocol MoleLinkRepository: AnyObject {
    /// 확인을 못 하면(로그인 전, 서버 실패) `unknown`이다.
    func lookUp(_ link: String) async -> MoleLinkLookup
}

/// 두더지 상태를 쥐고 `MoleLogic`에 소식을 넘긴다(#336). 링크 확인은 여기서 끝내고, 플랫폼에는 카드와 남은 할 일만 준다.
@MainActor
public final class MoleSession {
    public private(set) var state = MoleState()
    /// 링크 확인처럼 나중에 끝난 일로 카드나 할 일이 바뀌면 부른다.
    public var onOutput: ((MoleOutput) -> Void)?

    private let logic: MoleLogic
    private let links: any MoleLinkRepository

    public init(logic: MoleLogic = MoleLogic(), links: any MoleLinkRepository) {
        self.logic = logic
        self.links = links
    }

    /// 소식을 처리하고 지금 카드와 플랫폼이 할 일을 돌려준다.
    @discardableResult
    public func send(_ event: MoleEvent) -> MoleOutput {
        let (next, effects) = logic.reduce(state, event)
        state = next
        var platformEffects: [MoleEffect] = []
        for effect in effects {
            if case .lookUpLink(let link) = effect {
                lookUp(link)
            } else {
                platformEffects.append(effect)
            }
        }
        return MoleOutput(card: next.card, effects: platformEffects)
    }

    private func lookUp(_ link: String) {
        Task { [weak self, links] in
            let found = await links.lookUp(link)
            guard let self else { return }
            let before = state.card
            let output = send(.linkLookedUp(link: link, found))
            guard output.card != before || !output.effects.isEmpty else { return }
            onOutput?(output)
        }
    }
}
