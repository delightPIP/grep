import FeatureDesktop
import Testing

/// 두더지 상태를 쥔 세션. 웹 빠른 창과 맥이 함께 쓴다(ADR-0020, ADR-0031).
@MainActor
struct MoleSessionTests {
    @Test func 복사한링크가오면_확인을기다리지않고바로담기카드를돌려주는지() {
        // given
        let session = MoleSession()

        // when: COM-003 규칙 5
        let output = session.send(.clipboardLink("https://a.test/x"))

        // then
        #expect(output.card?.title == "! 복사한 링크")
        #expect(output.card?.closeAfterMs == MoleLogic.promptCardMs)
        #expect(output.effects.isEmpty)
    }

    @Test func 플랫폼이할일은_그대로돌려주는지() {
        // given
        let session = MoleSession()
        let card = session.send(.dropUnavailable).card

        // when
        let output = session.send(.cardButtonPressed(id: card?.id ?? -1, index: 0))

        // then
        #expect(output.effects == [.openQuick])
    }
}
