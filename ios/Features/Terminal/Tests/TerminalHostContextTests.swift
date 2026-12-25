import FeatureTerminalAdapter
import ItemDomain
import SwiftUI
import Testing

/// 터미널이 하단 탭 컨테이너에 넘기는 값. 보관함 선택 바가 목록에 없는 자료도 쓰게 선택을 통째로 준다(U12-B-05).
@MainActor
struct TerminalHostContextTests {
    @Test func 고른자료가있을때_컨텍스트를만들면_고른차례의자료와번호를함께주는지() {
        // given
        let picked = [
            ItemRef(number: 25, title: "보고서.pdf", kind: .file, source: "pdf"),
            ItemRef(number: 3, title: "기사", kind: .link, source: "example.com"),
        ]

        // when
        let context = TerminalHostContext(
            isKeyboardVisible: .constant(false),
            scrollToBottomTrigger: .constant(0),
            itemCount: 2,
            pickedItems: picked,
            sendCommand: { _ in }
        )

        // then
        #expect(context.pickedItems == picked)
        #expect(context.pickedNumbers == [3, 25])
    }
}
