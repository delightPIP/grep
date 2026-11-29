import DesktopDomain
import GrepCore
import Observation

/// 두더지 판단이 시키는 일을 실제로 하는 쪽(앱 조립 지점이 구현한다).
@MainActor
public protocol MoleEffectHandler: AnyObject {
    func lookUpLink(_ link: String) async -> MoleLinkLookup
    /// 저장 결과. 로그인 전이면 nil.
    func saveText(_ text: String) async -> MoleDropResult?
    func openQuick()
}

/// 두더지 상태를 쥐고 core `MoleLogic`(ADR-0020)에 소식을 넘긴다. 카드 닫을 시간을 재고, 시킨 일을 handler에 맡긴다.
@MainActor @Observable
public final class MoleController {
    public private(set) var card: MoleCard?

    @ObservationIgnored private var state = MoleState()
    @ObservationIgnored private let logic: MoleLogic
    @ObservationIgnored private weak var handler: (any MoleEffectHandler)?
    @ObservationIgnored private let sleeper: any Sleeper
    @ObservationIgnored private var expiry: Task<Void, Never>?

    public init(logic: MoleLogic = MoleLogic(), handler: any MoleEffectHandler, sleeper: any Sleeper = TaskSleeper()) {
        self.logic = logic
        self.handler = handler
        self.sleeper = sleeper
    }

    public func send(_ event: MoleEvent) {
        let previousID = state.card?.id
        let (next, effects) = logic.reduce(state, event)
        state = next
        card = next.card
        if next.card?.id != previousID { scheduleExpiry(next.card) }
        effects.forEach(run)
    }

    /// 떠 있는 카드를 닫는다(두더지를 숨길 때). 숨긴 동안 남은 카드가 클릭을 막지 않게 한다.
    public func dismissCard() {
        guard let id = state.card?.id else { return }
        send(.cardExpired(id: id))
    }

    /// 새 카드에 닫을 시간이 있으면 그 뒤 `cardExpired`를 보낸다. 옛 카드의 타이머는 멈춘다.
    private func scheduleExpiry(_ card: MoleCard?) {
        expiry?.cancel()
        expiry = nil
        guard let card, let ms = card.closeAfterMs else { return }
        expiry = Task { [weak self, sleeper] in
            await sleeper.sleep(for: .milliseconds(ms))
            guard !Task.isCancelled else { return }
            self?.send(.cardExpired(id: card.id))
        }
    }

    private func run(_ effect: MoleEffect) {
        guard let handler else { return }
        switch effect {
        case .openQuick:
            handler.openQuick()
        case .lookUpLink(let link):
            Task { [weak self] in
                let found = await handler.lookUpLink(link)
                self?.send(.linkLookedUp(link: link, found))
            }
        case .saveText(let text):
            Task { [weak self] in
                let result = await handler.saveText(text)
                self?.send(result.map(MoleEvent.dropFinished) ?? .dropUnavailable)
            }
        }
    }
}
