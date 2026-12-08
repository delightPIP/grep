import FeatureDesktop
import Testing

@MainActor
private final class StubLinkRepository: MoleLinkRepository {
    var result: MoleLinkLookup = .notSaved
    private(set) var asked: [String] = []

    func lookUp(_ link: String) async -> MoleLinkLookup {
        asked.append(link)
        return result
    }
}

/// #336 1부: 이미 저장한 링크 확인(COM-003 규칙 5)을 core 안에서 끝낸다.
@MainActor
struct MoleSessionTests {
    private let links = StubLinkRepository()

    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }

    @Test func 복사한링크가오면_링크확인은플랫폼에넘기지않고core가묻는지() async {
        // given
        let session = MoleSession(links: links)

        // when
        let output = session.send(.clipboardLink("https://a.test/x"))
        await settle()

        // then
        #expect(output.effects.isEmpty)
        #expect(links.asked == ["https://a.test/x"])
    }

    @Test func 저장하지않은링크이면_확인뒤담기카드를내보내는지() async {
        // given
        links.result = .notSaved
        let session = MoleSession(links: links)
        var outputs: [MoleOutput] = []
        session.onOutput = { outputs.append($0) }

        // when
        session.send(.clipboardLink("https://a.test/x"))
        await settle()

        // then
        #expect(outputs.count == 1)
        #expect(outputs.first?.card?.title == "복사한 링크 담기?")
        #expect(session.state.card?.closeAfterMs == MoleLogic.promptCardMs)
    }

    @Test func 이미저장한링크이면_확인뒤에도카드를내보내지않는지() async {
        // given
        links.result = .saved
        let session = MoleSession(links: links)
        var outputs: [MoleOutput] = []
        session.onOutput = { outputs.append($0) }

        // when
        session.send(.clipboardLink("https://a.test/x"))
        await settle()

        // then
        #expect(outputs.isEmpty)
        #expect(session.state.card == nil)
    }

    @Test func 플랫폼이할일은_그대로돌려주는지() {
        // given
        let session = MoleSession(links: links)
        let card = session.send(.dropUnavailable).card

        // when
        let output = session.send(.cardButtonPressed(id: card?.id ?? -1, index: 0))

        // then
        #expect(output.effects == [.openQuick])
    }
}
