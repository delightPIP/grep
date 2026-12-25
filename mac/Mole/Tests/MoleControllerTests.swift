import FeatureDesktop
import FeatureMacMole
import GrepCore
import GrepCoreTesting
import Testing

@MainActor
private final class FakeMoleHandler: MoleEffectHandler {
    var saveResult: MoleDropResult?
    var savedTexts: [String] = []
    var openQuickCount = 0
    var revivedNumbers: [[Int]] = []

    func saveText(_ text: String) async -> MoleDropResult? {
        savedTexts.append(text)
        return saveResult
    }

    func openQuick() { openQuickCount += 1 }
    func revive(_ numbers: [Int]) { revivedNumbers.append(numbers) }
}

@MainActor
struct MoleControllerTests {
    private let handler = FakeMoleHandler()
    private let sleeper = FakeSleeper()

    private func makeController() -> MoleController {
        MoleController(handler: handler, sleeper: sleeper)
    }

    private func savedOne() -> MoleDropResult {
        MoleDropResult(saved: 1, already: 0, inTrash: 0, alreadyNumbers: [], failures: [])
    }

    @Test func 결과카드를받았을때_3초가지나면_카드가닫히는지() async {
        // given
        let controller = makeController()
        controller.send(.dropFinished(savedOne()))
        await runCurrent()

        // when
        await sleeper.advance(by: .milliseconds(MoleLogic.resultCardMs))

        // then
        #expect(controller.card == nil)
    }

    @Test func 결과카드에마우스를올렸을때_3초가지나면_카드가남는지() async {
        // given: DSK-002 규칙 7
        let controller = makeController()
        controller.send(.dropFinished(savedOne()))
        await runCurrent()
        controller.send(.cardHoverChanged(true))
        await runCurrent()

        // when
        await sleeper.advance(by: .milliseconds(MoleLogic.resultCardMs * 2))

        // then
        #expect(controller.card?.tone == .ok)
    }

    @Test func 결과카드에서마우스를내렸을때_3초가지나면_카드가닫히는지() async {
        // given: DSK-002 규칙 7. 올려 둔 동안 지난 시간은 세지 않는다
        let controller = makeController()
        controller.send(.dropFinished(savedOne()))
        await runCurrent()
        controller.send(.cardHoverChanged(true))
        await runCurrent()
        await sleeper.advance(by: .milliseconds(MoleLogic.resultCardMs * 2))
        controller.send(.cardHoverChanged(false))
        await runCurrent()

        // when
        await sleeper.advance(by: .milliseconds(MoleLogic.resultCardMs - 1))
        let before = controller.card
        await sleeper.advance(by: .milliseconds(1))

        // then
        #expect(before != nil)
        #expect(controller.card == nil)
    }

    @Test func 카드가바뀐뒤_옛타이머가끝나면_새카드는남는지() async {
        // given
        let controller = makeController()
        controller.send(.dropFinished(savedOne()))
        await runCurrent()
        await sleeper.advance(by: .milliseconds(1000))

        // when
        controller.send(.shortcutFailed("다른 앱이 씀"))
        await runCurrent()
        await sleeper.advance(by: .milliseconds(2000))

        // then
        #expect(controller.card?.title == "✗ 단축키를 쓰지 못함")
    }

    @Test func 담기버튼을눌렀을때_saveText가불리고결과카드가뜨는지() async throws {
        // given
        handler.saveResult = savedOne()
        let controller = makeController()
        controller.send(.clipboardLink("https://example.com/a"))
        await runCurrent()
        let prompt = try #require(controller.card)

        // when
        controller.send(.cardButtonPressed(id: prompt.id, index: 0))
        await runCurrent()

        // then
        #expect(handler.savedTexts == ["https://example.com/a"])
        #expect(controller.card?.tone == .ok)
    }

    @Test func 링크를복사했을때_담기를누르기전이면_카드만뜨고저장하지않는지() async {
        // given: COM-003 규칙 5·8
        let controller = makeController()

        // when
        controller.send(.clipboardLink("https://example.com/a"))
        let shown = controller.card
        await runCurrent()

        // then
        #expect(shown?.title == "! 복사한 링크")
        #expect(handler.savedTexts.isEmpty)
    }

    @Test func 첫실행이고단축키도실패했을때_시작소식을보내면_첫실행카드를닫은뒤단축키카드가뜨는지() async throws {
        // given: DSK-003 규칙 4
        let controller = makeController()

        // when
        controller.sendStartupNotices(autostartEnabled: true, shortcutFailure: "다른 앱이 ⌃⇧G를 쓰는 중")
        let first = try #require(controller.card)
        controller.send(.cardButtonPressed(id: first.id, index: 0))
        let second = controller.card
        await runCurrent()
        await sleeper.advance(by: .milliseconds(MoleLogic.promptCardMs))

        // then
        #expect(first.title == "컴퓨터 켤 때 시작함")
        #expect(second?.title == "✗ 단축키를 쓰지 못함")
        #expect(second?.detail == ["다른 앱이 ⌃⇧G를 쓰는 중"])
        #expect(controller.card == nil)
    }

    @Test func 단축키만실패했을때_시작소식을보내면_단축키카드가바로뜨는지() {
        // given
        let controller = makeController()

        // when
        controller.sendStartupNotices(autostartEnabled: false, shortcutFailure: "다른 앱이 ⌃⇧G를 쓰는 중")

        // then
        #expect(controller.card?.title == "✗ 단축키를 쓰지 못함")
    }

    @Test func 알릴일이없을때_시작소식을보내면_카드가없는지() {
        // given
        let controller = makeController()

        // when
        controller.sendStartupNotices(autostartEnabled: false, shortcutFailure: nil)

        // then
        #expect(controller.card == nil)
    }

    @Test func 로그인전에담기를눌렀을때_로그인카드가뜨는지() async throws {
        // given
        handler.saveResult = nil
        let controller = makeController()
        controller.send(.clipboardLink("https://example.com/a"))
        await runCurrent()
        let prompt = try #require(controller.card)

        // when
        controller.send(.cardButtonPressed(id: prompt.id, index: 0))
        await runCurrent()

        // then
        #expect(controller.card?.title == "✗ 저장 안 됨: 로그인 필요")
    }

    @Test func 휴지통카드에서되살리기를눌렀을때_그번호들을되살리게하는지() throws {
        // given
        let controller = makeController()
        controller.send(.dropFinished(MoleDropResult(inTrash: 2, inTrashNumbers: [3, 9])))
        let card = try #require(controller.card)

        // when
        controller.send(.cardButtonPressed(id: card.id, index: 0))

        // then
        #expect(handler.revivedNumbers == [[3, 9]])
        #expect(handler.openQuickCount == 0)
    }

    @Test func 결과카드를눌렀을때_빠른창을여는지() async throws {
        // given
        let controller = makeController()
        controller.send(.dropFinished(savedOne()))
        let card = try #require(controller.card)

        // when
        controller.send(.cardPressed(id: card.id))

        // then
        #expect(handler.openQuickCount == 1)
        #expect(controller.card == nil)
    }

    @Test func 숨김카드가떠있을때_카드를치우면_카드가없는지() {
        // given
        let controller = makeController()
        controller.send(.hiding)

        // when
        controller.dismissCard()

        // then
        #expect(controller.card == nil)
    }
}
