import GrepCore
import GrepCoreTesting
import Testing
import TerminalDomain
@testable import FeatureTerminal
import FeatureTerminalInterface

/// #336 2-2: 두더지 창이 넘긴 것을 저장하고, 합친 결과를 터미널 상태(`finishedDrops`)로 돌려준다(DSK-002).
@MainActor
struct TerminalRelayedDropTests {
    private typealias Fixture = TerminalFixture

    private static let uploadJSON = #"{"uploadId":"up-1","uploadUrl":"https://storage.test/put/1"}"#

    private static func storedJSON(_ result: String, number: Int) -> String {
        #"{"result":"\#(result)","item":{"number":\#(number),"kind":"link","title":"t","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}}"#
    }

    @Test func 두더지가파일을넘겼을때_다저장하면_합친결과를그id로돌려주는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        let files = [DroppedFile(id: "a", name: "a.pdf", size: 10), DroppedFile(id: "b", name: "b.mov", size: 10)]

        // when
        await fixture.send(.relayedDrop(id: "drop-1", files: files))
        await fixture.respond(status: 201, json: Self.uploadJSON)
        await fixture.respond(json: Self.storedJSON("duplicate", number: 7))
        await fixture.respond(status: 413, json: #"{"code":"too_large","fileName":"b.mov","bytes":30000000}"#)

        // then
        #expect(fixture.state.finishedDrops == [FinishedDrop(
            id: "drop-1",
            result: SaveTally(
                already: 1, alreadyNumbers: [7],
                failures: [.tooLarge(fileName: "b.mov", bytes: 30_000_000)],
                failedFileNames: ["b.mov"]
            )
        )])
        #expect(fixture.state.lines.last == .saveFailed(reason: .tooLarge(fileName: "b.mov", bytes: 30_000_000), recovery: .file(name: "b.mov")))
    }

    @Test func 두더지가링크를넘겼을때_저장하면_한건결과를돌려주는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()

        // when
        await fixture.send(.relayedPaste(id: "drop-2", text: "https://example.com/a"))
        await fixture.respond(status: 201, json: Self.storedJSON("saved", number: 35))

        // then
        #expect(fixture.state.finishedDrops == [FinishedDrop(id: "drop-2", result: SaveTally(saved: 1))])
    }

    @Test func 로그인이끝났을때_두더지가넘기면_결과없이돌려주는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        fixture.auth.token = nil

        // when
        await fixture.send(.relayedPaste(id: "drop-3", text: "메모"))

        // then: 두더지는 `로그인 필요` 카드를 띄운다
        #expect(fixture.state.finishedDrops == [FinishedDrop(id: "drop-3", result: nil)])
    }

    @Test func 결과가쌓이면_최근것만남기는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        fixture.auth.token = nil

        // when
        for index in 0..<(FinishedDrop.kept + 2) {
            await fixture.send(.relayedPaste(id: "drop-\(index)", text: "메모"))
        }

        // then
        #expect(fixture.state.finishedDrops.count == FinishedDrop.kept)
        #expect(fixture.state.finishedDrops.last?.id == "drop-\(FinishedDrop.kept + 1)")
    }

    @Test func 화면에서놓으면_결과를돌려주지않는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()

        // when
        await fixture.send(.pasted(text: "https://example.com/a"))
        await fixture.respond(status: 201, json: Self.storedJSON("saved", number: 35))

        // then
        #expect(fixture.state.finishedDrops.isEmpty)
    }
}
