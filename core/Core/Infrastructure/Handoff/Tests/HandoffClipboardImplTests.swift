import ClipboardTesting
import HandoffInfrastructure
import Testing

/// 클립보드 거부를 넣지 못함으로 돌려준다(COM-008 `클립보드 거부`).
@MainActor
struct HandoffClipboardImplTests {
    @Test(arguments: [true, false])
    func 넘길글이있을때_복사하면_넣었는지를돌려주는지(isAllowed: Bool) async {
        // given
        let clipboard = FakeClipboard()
        clipboard.failure = isAllowed ? nil : .denied

        // when
        let isCopied = await HandoffClipboardImpl(clipboard: clipboard).copy("넘길 글")

        // then
        #expect(isCopied == isAllowed)
        #expect(clipboard.copied == ["넘길 글"])
    }
}
