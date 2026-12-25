import FeatureDesktop
import JavaScriptKit
import PresentationCommon

// 두더지 판단(ADR-0020)을 JS로 내보낸다. 빠른 창의 웹 앱이 두더지 창이 보낸 소식을 넘기고, 카드와 할 일을 받아 되돌려 보낸다.
// 받는 쪽 짝은 `web/features/desktop-mole/mole-brain.ts`.

@MainActor
enum WebMole {
    private static let session = MoleSession()

    static func handle(_ event: String) -> String {
        guard let json = ViewJSON(text: event), let parsed = MoleEvent(viewJSON: json) else {
            return MoleOutput(card: session.state.card, effects: []).viewJSON.text
        }
        return session.send(parsed).viewJSON.text
    }
}

/// [event]는 소식 JSON(`MoleEvent(viewJSON:)`). 처리 결과(`MoleOutput.viewJSON`)를 JSON 글로 돌려준다.
/// 모르는 소식이면 상태를 바꾸지 않고 지금 카드만 돌려준다.
@JS func moleHandle(event: String) -> String {
    MainActor.assumeIsolated { WebMole.handle(event) }
}
