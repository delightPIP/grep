import DesktopDomain
import GrepCore
import JavaScriptKit

// 두더지 판단(ADR-0020)을 JS로 내보낸다. 빠른 창의 웹 앱이 두더지 창이 보낸 소식을 넘기고, 카드와 할 일을 받아 되돌려 보낸다.
// 받는 쪽 짝은 `web/features/desktop-mole/mole-brain.ts`.

@MainActor
private enum MoleSession {
    static var state = MoleState()
    static let logic = MoleLogic()
}

/// [event]는 소식 JSON(`MoleEvent(viewJSON:)`). 처리 결과(`MoleOutput.viewJSON`)를 JSON 글로 돌려준다.
/// 모르는 소식이면 상태를 바꾸지 않고 지금 카드만 돌려준다.
@JS func moleHandle(event: String) -> String {
    MainActor.assumeIsolated {
        guard let json = ViewJSON(text: event), let parsed = MoleEvent(viewJSON: json) else {
            return MoleOutput(card: MoleSession.state.card, effects: []).viewJSON.text
        }
        let (next, effects) = MoleSession.logic.reduce(MoleSession.state, parsed)
        MoleSession.state = next
        return MoleOutput(card: next.card, effects: effects).viewJSON.text
    }
}
