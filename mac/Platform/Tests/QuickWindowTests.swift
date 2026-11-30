import AppKit
import Carbon.HIToolbox
import CoreGraphics
import GrepMacPlatform
import Testing

struct QuickWindowTests {
    @Test func 빠른창크기를보면_정책값420x548인지() {
        // given / when / then: DSK-003 값, Windows lib.rs inner_size(420, 548)
        #expect(QuickWindow.size == CGSize(width: 420, height: 548))
    }

    @Test func 글자를조합하지않을때_Esc를누르면_빠른창을닫는지() {
        // given / when
        let closes = QuickWindow.closes(keyCode: UInt16(kVK_Escape), isComposing: false)

        // then: DSK-003 규칙 3
        #expect(closes)
    }

    @Test func 한글을조합하는중일때_Esc를누르면_닫지않는지() {
        // given / when: 조합 취소에 쓰는 Esc는 넘긴다(Windows quick-control.ts isComposing)
        let closes = QuickWindow.closes(keyCode: UInt16(kVK_Escape), isComposing: true)

        // then
        #expect(!closes)
    }

    @Test func Esc가아닌키일때_누르면_닫지않는지() {
        // given / when
        let closes = QuickWindow.closes(keyCode: UInt16(kVK_ANSI_G), isComposing: false)

        // then
        #expect(!closes)
    }

    @Test func 빠른창이열려있을때_앱모양을보면_Dock에아이콘이있는지() {
        // given / when: Windows 빠른 창이 작업 표시줄에 뜨는 것과 같다(DSK-003 규칙 9)
        let policy = QuickWindow.activationPolicy(isOpen: true)

        // then
        #expect(policy == .regular)
    }

    @Test func 빠른창이닫혀있을때_앱모양을보면_메뉴막대에만있는지() {
        // given / when: 평소에는 메뉴 막대 앱이다(ADR-0021)
        let policy = QuickWindow.activationPolicy(isOpen: false)

        // then
        #expect(policy == .accessory)
    }
}
