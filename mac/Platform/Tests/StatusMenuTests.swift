import AppKit
@testable import GrepMacPlatform
import Testing

@MainActor
struct StatusMenuTests {
    private final class LoginState {
        var isOn = false
    }

    private func makeMenu(_ state: LoginState) -> StatusMenu {
        StatusMenu(
            actions: .init(
                openQuick: {},
                hideForAnHour: {},
                showMole: {},
                isAutostartOn: { state.isOn },
                setAutostart: { on in
                    state.isOn = on
                    return on
                },
                setClipboardLinks: { _ in }
            ),
            clipboardLinksOn: true
        )
    }

    @Test
    func 메뉴를만든뒤로그인항목이켜졌을때_메뉴를열면_시작체크가켜지는지() throws {
        // given
        let state = LoginState()
        let statusMenu = makeMenu(state)
        let menu = try #require(statusMenu.autostartItem.menu)
        #expect(statusMenu.autostartItem.state == .off)

        // when
        state.isOn = true
        statusMenu.menuNeedsUpdate(menu)

        // then
        #expect(statusMenu.autostartItem.state == .on)
    }

    @Test
    func 첫실행에서이미켜진채로만들었을때_시작체크가켜진채로시작하는지() {
        // given
        let state = LoginState()
        state.isOn = true

        // when
        let statusMenu = makeMenu(state)

        // then
        #expect(statusMenu.autostartItem.state == .on)
    }
}
