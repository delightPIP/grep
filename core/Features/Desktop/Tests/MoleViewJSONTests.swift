import FeatureDesktop
import PresentationCommon
import Testing

/// #316 두더지 소식·상태의 화면 JSON(웹 두더지 화면과 주고받는 모양, ADR-0020).
struct MoleViewJSONTests {
    private func event(_ text: String) -> MoleEvent? {
        ViewJSON(text: text).flatMap(MoleEvent.init(viewJSON:))
    }

    @Test(arguments: [
        (#"{"type":"hover","entering":true}"#, MoleEvent.hoverChanged(true)),
        (#"{"type":"status","itemCount":34,"selectionCount":2}"#, .statusChanged(MoleStatus(itemCount: 34, selectionCount: 2))),
        (#"{"type":"status"}"#, .statusChanged(nil)),
        (#"{"type":"dragEntered"}"#, .dragEntered),
        (#"{"type":"dragLeft"}"#, .dragLeft),
        (#"{"type":"dropSaving"}"#, .dropSaving),
        (#"{"type":"dropUnavailable"}"#, .dropUnavailable),
        (#"{"type":"clipboardLink","link":"https://a.test/x"}"#, .clipboardLink("https://a.test/x")),
        (#"{"type":"autostartEnabled"}"#, .autostartEnabled),
        (#"{"type":"hiding"}"#, .hiding),
        (#"{"type":"shortcutFailed","reason":"이미 쓰는 중"}"#, .shortcutFailed("이미 쓰는 중")),
        (#"{"type":"cardExpired","id":3}"#, .cardExpired(id: 3)),
        (#"{"type":"cardButtonPressed","id":3,"index":1}"#, .cardButtonPressed(id: 3, index: 1)),
        (#"{"type":"cardPressed","id":3}"#, .cardPressed(id: 3)),
        (#"{"type":"cardHover","entering":true}"#, .cardHoverChanged(true)),
        (#"{"type":"hidingEnded"}"#, .hidingEnded),
    ])
    func 웹이보낸소식을_읽으면_같은소식인지(text: String, expected: MoleEvent) {
        // given / when / then
        #expect(event(text) == expected)
    }

    @Test func 놓기결과소식을_읽으면_실패이유까지읽는지() {
        // given
        let text = #"{"type":"dropFinished","saved":1,"already":1,"inTrash":0,"alreadyNumbers":[6],"failures":[{"kind":"unsupportedFormat","fileExtension":"exe"},{"kind":"tooLarge","fileName":"a.pdf","bytes":10},{"kind":"disconnected"},{"kind":"timedOut"},{"kind":"serverError"}]}"#

        // when
        let decoded = event(text)

        // then
        #expect(decoded == .dropFinished(MoleDropResult(
            saved: 1, already: 1, inTrash: 0, alreadyNumbers: [6],
            failures: [.unsupportedFormat(fileExtension: "exe"), .tooLarge(fileName: "a.pdf", bytes: 10), .disconnected, .timedOut, .serverError]
        )))
    }

    @Test func 놓기결과에읽지못함이있을때_읽으면_이름까지읽는지() {
        // given: U9-A-04
        let text = #"{"type":"dropFinished","saved":0,"already":0,"inTrash":0,"alreadyNumbers":[],"failures":[{"kind":"unreadable"}],"failedFileNames":["사진 폴더"]}"#

        // when
        let decoded = event(text)

        // then
        #expect(decoded == .dropFinished(MoleDropResult(failures: [.unreadable], failedFileNames: ["사진 폴더"])))
    }

    @Test func 스무개를넘게놓은결과를_읽으면_나머지수까지읽는지() {
        // given: DSK-002 규칙 13
        let text = #"{"type":"dropFinished","saved":20,"already":0,"inTrash":0,"alreadyNumbers":[],"failures":[],"skipped":5}"#

        // when
        let decoded = event(text)

        // then
        #expect(decoded == .dropFinished(MoleDropResult(saved: 20), skipped: 5))
    }

    @Test func 모르는소식이거나모양이틀리면_읽지않는지() {
        // given / when / then
        #expect(event(#"{"type":"nope"}"#) == nil)
        #expect(event(#"{"type":"hover"}"#) == nil)
        #expect(event(#"{"type":"cardExpired","id":"3"}"#) == nil)
    }

    @Test func 카드와할일을_화면JSON으로쓰면_웹이그릴모양인지() {
        // given
        let card = MoleCard(
            id: 4, kind: .prompt, tone: .info, title: "복사한 링크 담기?", detail: ["https://a.test/x"],
            buttons: [MoleCardButton(label: "담기", action: .saveLink("https://a.test/x"))], pressOpensQuick: false, closeAfterMs: 8000
        )

        // when
        let json = MoleOutput(card: card, effects: [.saveText("메모"), .openQuick]).viewJSON

        // then
        let expected: ViewJSON = .object([
            "card": .object([
                "id": .int(4), "tone": .string("info"), "title": .string("복사한 링크 담기?"),
                "detail": .strings(["https://a.test/x"]), "buttons": .strings(["담기"]),
                "pressOpensQuick": .bool(false), "closeAfterMs": .int(8000),
            ]),
            "effects": .array([
                .kind("saveText", ["text": .string("메모")]),
                .kind("openQuick"),
            ]),
        ])
        #expect(json == expected)
    }

    @Test func 카드가없고닫을시간도없으면_null로쓰는지() {
        // given
        let sticky = MoleCard(id: 1, kind: .saving, tone: .info, title: "저장 중…", detail: [], buttons: [], pressOpensQuick: false, closeAfterMs: nil)

        // when
        let none = MoleOutput(card: nil, effects: []).viewJSON
        let stickyJSON = MoleOutput(card: sticky, effects: []).viewJSON

        // then
        #expect(none == .object(["card": .null, "effects": .array([])]))
        #expect(stickyJSON["card"]?["closeAfterMs"] == .null)
    }
}
