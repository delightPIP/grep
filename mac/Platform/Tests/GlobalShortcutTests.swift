import Carbon.HIToolbox
import GrepMacPlatform
import Testing

@MainActor
private final class FakeRegistrar: HotKeyRegistering {
    var status: OSStatus = noErr
    var registered: [HotKey] = []
    var handler: (@MainActor () -> Void)?

    func register(_ key: HotKey, handler: @escaping @MainActor () -> Void) -> OSStatus {
        registered.append(key)
        self.handler = handler
        return status
    }
}

@MainActor
struct GlobalShortcutTests {
    @Test func 단축키등록이실패하면_shortcutFailed를보내는지() {
        // given
        let registrar = FakeRegistrar()
        registrar.status = OSStatus(eventHotKeyExistsErr)
        let shortcut = GlobalShortcut(registrar: registrar)

        // when
        let reason = shortcut.start(.quickDefault) {}

        // then
        #expect(reason == "다른 앱이 ⌃⇧G를 쓰는 중")
    }

    @Test func 단축키등록이성공하면_누를때빠른창을여닫는지() {
        // given
        let registrar = FakeRegistrar()
        let shortcut = GlobalShortcut(registrar: registrar)
        var pressed = 0

        // when
        let reason = shortcut.start(.quickDefault) { pressed += 1 }
        registrar.handler?()

        // then
        #expect(reason == nil)
        #expect(registrar.registered == [.quickDefault])
        #expect(pressed == 1)
    }

    @Test func 맥기본단축키일때_값을보면_Control_Shift_G인지() {
        // given / when / then: DSK-003 맥 기본 단축키(#331 9번). ⌘⇧G는 Finder·Safari·Xcode와 겹쳐 쓰지 않는다
        #expect(HotKey.quickDefault == HotKey(keyCode: UInt32(kVK_ANSI_G), modifiers: UInt32(controlKey | shiftKey)))
    }
}
