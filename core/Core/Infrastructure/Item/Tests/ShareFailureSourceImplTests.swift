import ItemDomain
import ItemInfrastructure
import ItemTesting
import Testing

/// 공유 실패를 꺼내지 못해도 알림 없이 계속한다(MOB-003 규칙 6).
@MainActor
struct ShareFailureSourceImplTests {
    private final class BrokenInbox: ShareFailureInbox {
        func take() async throws(ShareFailureInboxError) -> [ShareFailureNotice] { throw .unavailable }
    }

    @Test func 실패가쌓였을때_꺼내면_그대로돌려주는지() async {
        // given
        let notice = ShareFailureNotice(name: "a.pdf", reason: .timedOut)
        let inbox = FakeShareFailureInbox(notices: [notice])

        // when
        let taken = await ShareFailureSourceImpl(inbox: inbox).take()

        // then
        #expect(taken == [notice])
        #expect(inbox.remaining.isEmpty)
    }

    @Test func 저장소를읽지못할때_꺼내면_빈배열인지() async {
        // given
        let sut = ShareFailureSourceImpl(inbox: BrokenInbox())

        // when
        let taken = await sut.take()

        // then
        #expect(taken.isEmpty)
    }
}
