import FeatureDesktop
import Observation
import TimeInfrastructure

/// 두더지 판단이 시키는 일을 실제로 하는 쪽(앱 조립 지점이 구현한다).
@MainActor
public protocol MoleEffectHandler: AnyObject {
    /// 저장 결과. 로그인 전이면 nil.
    func saveText(_ text: String) async -> MoleDropResult?
    func openQuick()
    /// 휴지통 카드의 `되살리기`(DSK-002). 빠른 창 터미널에 `되살리기 N…`을 실행하고 빠른 창을 연다(Windows 두더지와 같다).
    func revive(_ numbers: [Int])
}

/// core `MoleSession`(ADR-0020)에 소식을 넘긴다. 카드 닫을 시간을 재고, 시킨 일을 handler에 맡긴다.
@MainActor @Observable
public final class MoleController {
    public private(set) var card: MoleCard?

    @ObservationIgnored private let session: MoleSession
    @ObservationIgnored private weak var handler: (any MoleEffectHandler)?
    @ObservationIgnored private let sleeper: any Sleeper
    @ObservationIgnored private var expiry: Task<Void, Never>?

    public init(
        logic: MoleLogic = MoleLogic(),
        handler: any MoleEffectHandler,
        sleeper: any Sleeper = TaskSleeper()
    ) {
        session = MoleSession(logic: logic)
        self.handler = handler
        self.sleeper = sleeper
    }

    public func send(_ event: MoleEvent) {
        apply(session.send(event))
    }

    /// 앱이 켜지며 알릴 것. 첫 실행 카드가 먼저다. 단축키 실패 카드는 core가 첫 실행 카드를 닫은 뒤에 보인다
    /// (DSK-003 규칙 4, Windows `startup_notices`).
    public func sendStartupNotices(autostartEnabled: Bool, shortcutFailure: String?) {
        if autostartEnabled { send(.autostartEnabled) }
        if let shortcutFailure { send(.shortcutFailed(shortcutFailure)) }
    }

    /// 떠 있는 카드를 닫는다(두더지를 숨길 때). 숨긴 동안 남은 카드가 클릭을 막지 않게 한다.
    public func dismissCard() {
        guard let id = card?.id else { return }
        send(.cardExpired(id: id))
    }

    private func apply(_ output: MoleOutput) {
        let previous = card
        card = output.card
        // 같은 카드라도 마우스를 올리고 내리면 닫을 시간이 바뀐다(DSK-002 규칙 7). 그때는 시간을 새로 잰다.
        if output.card?.id != previous?.id || output.card?.closeAfterMs != previous?.closeAfterMs {
            scheduleExpiry(output.card)
        }
        output.effects.forEach(run)
    }

    /// 카드에 닫을 시간이 있으면 그 뒤 `cardExpired`를 보낸다. 앞서 재던 타이머는 멈춘다.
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
        case .saveText(let text):
            Task { [weak self] in
                let result = await handler.saveText(text)
                self?.send(result.map { .dropFinished($0) } ?? .dropUnavailable)
            }
        case .revive(let numbers):
            handler.revive(numbers)
        }
    }
}
