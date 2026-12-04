import DesktopData
import DesktopDomain
import GrepAppRoot
import GrepCore
import JavaScriptKit

// 두더지 판단(ADR-0020)을 JS로 내보낸다. 빠른 창의 웹 앱이 두더지 창이 보낸 소식을 넘기고, 카드와 할 일을 받아 되돌려 보낸다.
// 이미 저장한 링크 확인은 core 세션이 앱 포트로 끝내고(#336), 바뀐 카드는 `MoleOutputBridge`로 나중에 보낸다.
// 받는 쪽 짝은 `web/features/desktop-mole/mole-brain.ts`.

/// 링크 확인처럼 나중에 끝난 판단 결과를 받는 JS 쪽.
@JS protocol MoleOutputBridge {
    func send(output: String)
}

@MainActor
enum WebMole {
    private static var session: MoleSession?
    private static var outputHost: (any MoleOutputBridge)?

    /// 앱 포트가 생기면 부른다. 그 전에 온 소식은 카드 없이 답한다.
    static func start(platform: PlatformServices) {
        let session = MoleSession(
            links: MoleLinkRepositoryImpl(transport: platform.httpTransport, authService: platform.authService)
        )
        session.onOutput = { output in outputHost?.send(output: output.viewJSON.text) }
        self.session = session
    }

    static func connect(_ host: any MoleOutputBridge) {
        outputHost = host
    }

    static func handle(_ event: String) -> String {
        guard let session else { return MoleOutput(card: nil, effects: []).viewJSON.text }
        guard let json = ViewJSON(text: event), let parsed = MoleEvent(viewJSON: json) else {
            return MoleOutput(card: session.state.card, effects: []).viewJSON.text
        }
        return session.send(parsed).viewJSON.text
    }
}

/// 나중에 끝난 판단 결과를 받을 곳을 둔다. 빠른 창이 `moleHandle`보다 먼저 부른다.
@JS func moleConnect(host: any MoleOutputBridge) {
    nonisolated(unsafe) let host = host
    MainActor.assumeIsolated { WebMole.connect(host) }
}

/// [event]는 소식 JSON(`MoleEvent(viewJSON:)`). 처리 결과(`MoleOutput.viewJSON`)를 JSON 글로 돌려준다.
/// 모르는 소식이면 상태를 바꾸지 않고 지금 카드만 돌려준다.
@JS func moleHandle(event: String) -> String {
    MainActor.assumeIsolated { WebMole.handle(event) }
}
