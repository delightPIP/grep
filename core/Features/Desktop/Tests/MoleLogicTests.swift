import FeatureDesktop
import ItemDomain
import Testing

/// #316 두더지 판단(DSK-001·002, COM-003, ADR-0020).
struct MoleLogicTests {
    private let logic = MoleLogic()

    private func run(_ events: [MoleEvent], from start: MoleState = MoleState()) -> (MoleState, [MoleEffect]) {
        var state = start
        var effects: [MoleEffect] = []
        for event in events {
            let (next, more) = logic.reduce(state, event)
            state = next
            effects += more
        }
        return (state, effects)
    }

    private func lines(_ card: MoleCard?) -> [String] {
        guard let card else { return [] }
        return [card.title] + card.detail
    }

    private func result(
        saved: Int = 0, already: Int = 0, inTrash: Int = 0, alreadyNumbers: [Int] = [], failures: [SaveFailure] = []
    ) -> MoleDropResult {
        MoleDropResult(saved: saved, already: already, inTrash: inTrash, alreadyNumbers: alreadyNumbers, failures: failures)
    }

    @Test func 로그인전에_마우스를올리면_단축키와끌어다놓기두줄을보이고내리면닫는지() {
        // given / when
        let (shown, _) = run([.hoverChanged(true)])
        let (closed, _) = run([.hoverChanged(false)], from: shown)

        // then: DSK-001 사용자 문구(자료 수 줄은 빠른 창이 알려 준 뒤에만)
        #expect(lines(shown.card) == ["누르기 열기 · Ctrl Shift G", "끌어다 놓기 저장"])
        #expect(shown.card?.closeAfterMs == nil)
        #expect(closed.card == nil)
    }

    @Test func 빠른창이자료수를알렸을때_마우스를올리면_그렙자료수선택수줄이맨위인지() {
        // given / when
        let (state, _) = run([.statusChanged(MoleStatus(itemCount: 34, selectionCount: 2)), .hoverChanged(true)])

        // then
        #expect(lines(state.card) == ["그렙  자료 34 · 선택 2", "누르기 열기 · Ctrl Shift G", "끌어다 놓기 저장"])
    }

    @Test func 다른카드가떠있을때_마우스를올리고내려도_그카드를두는지() {
        // given
        let (prompt, _) = run([.clipboardLink("https://a.test/x")])

        // when
        let (state, _) = run([.hoverChanged(true), .hoverChanged(false)], from: prompt)

        // then
        #expect(state.card == prompt.card)
    }

    @Test func 끌어오면_놓으면저장과받는형식을보이고나가면닫는지() {
        // given / when
        let (dragging, _) = run([.dragEntered])
        let (left, _) = run([.dragLeft], from: dragging)

        // then: DSK-002, 받는 형식은 COM-004
        #expect(lines(dragging.card) == ["놓으면 저장", "링크 · 글 · 이미지 · PDF · md · docx"])
        #expect(left.card == nil)
    }

    @Test func 놓아서저장중일때_저장중카드를닫지않고두는지() {
        // given / when
        let (state, _) = run([.dragEntered, .dropSaving])

        // then
        #expect(lines(state.card) == ["저장 중…"])
        #expect(state.card?.closeAfterMs == nil)
    }

    @Test func 저장되고이미저장된것도있을때_저장됨카드를3초보이고누르면빠른창을여는지() {
        // given
        let (state, _) = run([.dropFinished(result(saved: 1, already: 1, alreadyNumbers: [6]))])

        // when
        let (pressed, effects) = run([.cardPressed(id: state.card!.id)], from: state)

        // then: DSK-002 로그 카드 3초
        #expect(lines(state.card) == [
            "✓ 저장됨  1건", "  요약 생성 중", "! 이미 저장됨 → 6번 (새로 만들지 않음)", "→ 누르면 그렙 열기 · 3초 뒤 닫힘",
        ])
        #expect(state.card?.closeAfterMs == 3000)
        #expect(state.card?.pressOpensQuick == true)
        #expect(pressed.card == nil)
        #expect(effects == [.openQuick])
    }

    @Test func 모두받지않는형식일때_저장안됨카드를닫기까지남기는지() {
        // given / when: U5-B-06 (DSK-002 규칙 8)
        let failures: [SaveFailure] = [.unsupportedFormat(fileExtension: "zip"), .unsupportedFormat(fileExtension: "exe")]
        let (state, _) = run([.dropFinished(result(failures: failures))])

        // then
        #expect(lines(state.card) == ["✗ 저장 안 됨: 받지 않는 형식 (.zip) · 받지 않는 형식 (.exe)"])
        #expect(state.card?.closeAfterMs == nil)
        #expect(state.card?.buttons == [MoleCardButton(label: "닫기", action: .close)])
        #expect(state.card?.tone == .error)
    }

    @Test func 일부가받지않는형식일때_실패이유와저장된건수를닫기까지남기는지() {
        // given / when
        let (state, _) = run([.dropFinished(result(saved: 1, failures: [.unsupportedFormat(fileExtension: "exe")]))])

        // then: ✗가 있으면 저절로 닫지 않는다(DSK-002 규칙 8)
        #expect(lines(state.card) == ["✗ 저장 안 됨: 받지 않는 형식 (.exe)", "✓ 저장됨  1건"])
        #expect(state.card?.closeAfterMs == nil)
        #expect(state.card?.buttons == [MoleCardButton(label: "닫기", action: .close)])
    }

    @Test(arguments: [
        (SaveFailure.disconnected, "✗ 저장 안 됨: 연결 없음"),
        (.timedOut, "✗ 저장 안 됨: 응답 없음"),
        (.serverError, "✗ 저장 안 됨: 서버 오류"),
        (.tooLarge(fileName: "big.pdf", bytes: 31_457_280), "✗ 저장 안 됨: 20MB 넘음 (big.pdf · 30MB)"),
        (.textTooLarge(bytes: 2_306_867, limitMegabytes: 2), "✗ 저장 안 됨: 2MB 넘음 (글 · 2.2MB)"),
    ])
    func 실패이유마다_카드첫줄을정책낱말로쓰는지(failure: SaveFailure, title: String) {
        // given / when
        let (state, _) = run([.dropFinished(result(failures: [failure]))])

        // then
        #expect(state.card?.title == title)
    }

    @Test func 모두이미저장한자료일때_이미저장됨과번호를3초보이는지() {
        // given / when
        let (state, _) = run([.dropFinished(result(already: 2, alreadyNumbers: [3, 5]))])

        // then: COM-001
        #expect(lines(state.card) == ["! 이미 저장됨 → 3번, 5번 (새로 만들지 않음)"])
        #expect(state.card?.closeAfterMs == 3000)
    }

    @Test func 휴지통에있는자료를놓았을때_번호와되살리기버튼을보이고누르면revive효과인지() {
        // given: U5-B-05 (DSK-002)
        let tally = MoleDropResult(inTrash: 2, inTrashNumbers: [3, 9])
        let (state, _) = run([.dropFinished(tally)])

        // when
        let (pressed, effects) = run([.cardButtonPressed(id: state.card!.id, index: 0)], from: state)

        // then
        #expect(lines(state.card) == ["! 휴지통에 있음 → 3번, 9번"])
        #expect(state.card?.buttons == [MoleCardButton(label: "되살리기", action: .revive([3, 9]))])
        #expect(pressed.card == nil)
        #expect(effects == [.revive([3, 9])])
    }

    @Test func 파일저장이실패했을때_카드제목에파일명이포함되는지() {
        // given / when: U5-C-01 (DSK-002)
        let tally = MoleDropResult(
            failures: [.unsupportedFormat(fileExtension: "zip"), .disconnected],
            failedFileNames: ["archive.zip", "doc.pdf"]
        )
        let (state, _) = run([.dropFinished(tally)])

        // then
        #expect(state.card?.title == "✗ 저장 안 됨: 받지 않는 형식 (.zip) (archive.zip) · 연결 없음 (doc.pdf)")
    }

    @Test func 폴더나읽지못한항목을놓았을때_읽지못함과이름을묶어보이는지() {
        // given / when: U9-A-03·04 (DSK-002)
        let tally = MoleDropResult(
            saved: 1,
            failures: [.unreadable, .unreadable],
            failedFileNames: ["사진 폴더", "메모.rtf"]
        )
        let (state, _) = run([.dropFinished(tally)])

        // then
        #expect(lines(state.card) == ["✗ 저장 안 됨: 읽지 못함 (사진 폴더, 메모.rtf)", "✓ 저장됨  1건"])
    }

    @Test func 스무개를넘게놓았을때_앞20개를저장하면_나머지수를닫기까지알리는지() {
        // given: DSK-002 규칙 13, 값 한 번에 놓는 항목 수 20개
        let dropped = 25

        // when
        let (state, _) = run([.dropFinished(result(saved: MoleLogic.maxDropItems), skipped: dropped - MoleLogic.maxDropItems)])

        // then: ✗ 줄이라 저절로 닫지 않는다(규칙 8)
        #expect(MoleLogic.maxDropItems == 20)
        #expect(lines(state.card) == ["✗ 저장 안 됨: 20개 넘음 (나머지 5개)", "✓ 저장됨  20건"])
        #expect(state.card?.tone == .error)
        #expect(state.card?.closeAfterMs == nil)
        #expect(state.card?.buttons == [MoleCardButton(label: "닫기", action: .close)])
    }

    @Test func 스무개를넘게놓고실패도있을때_결과를보이면_넘은수가파일이름보다앞에오는지() {
        // given: 파일 이름은 길어서 카드에서 잘릴 수 있다
        let tally = MoleDropResult(saved: 19, failures: [.unsupportedFormat(fileExtension: "zip")], failedFileNames: ["a.zip"])

        // when
        let (state, _) = run([.dropFinished(tally, skipped: 1)])

        // then
        #expect(lines(state.card) == ["✗ 저장 안 됨: 20개 넘음 (나머지 1개) · 받지 않는 형식 (.zip) (a.zip)", "✓ 저장됨  19건"])
    }

    @Test func 스무개를넘게놓았는데휴지통에있던것이있을때_결과를보이면_되살리기버튼도두는지() {
        // given
        let tally = MoleDropResult(saved: 19, inTrash: 1, inTrashNumbers: [3])

        // when
        let (state, _) = run([.dropFinished(tally, skipped: 2)])

        // then
        #expect(lines(state.card) == ["✗ 저장 안 됨: 20개 넘음 (나머지 2개)", "✓ 저장됨  19건", "! 휴지통에 있음 → 3번"])
        #expect(state.card?.buttons.map(\.label) == ["되살리기", "닫기"])
    }

    @Test func 빠른창이받지못할때_로그인필요카드에서로그인을누르면빠른창을여는지() {
        // given
        let (state, _) = run([.dropUnavailable])

        // when
        let (pressed, effects) = run([.cardButtonPressed(id: state.card!.id, index: 0)], from: state)

        // then
        #expect(lines(state.card) == ["✗ 저장 안 됨: 로그인 필요", "  두더지를 눌러 로그인"])
        #expect(state.card?.buttons.map(\.label) == ["로그인", "닫기"])
        #expect(state.card?.closeAfterMs == nil)
        #expect(pressed.card == nil)
        #expect(effects == [.openQuick])
    }

    @Test func 링크를복사했을때_담을지물으면_도메인과경로만보이고시키는일이없는지() {
        // given: COM-003 규칙 5. 담기를 누르기 전에는 복사한 링크를 서버로 보내지 않는다
        let link = "https://a.test/x?token=secret#part"

        // when
        let (state, effects) = run([.clipboardLink(link)])

        // then
        #expect(lines(state.card) == ["! 복사한 링크", "a.test/x · 담기?"])
        #expect(effects.isEmpty)
    }

    @Test func 담기카드가떠있을때_담기를누르면_그때링크를저장하게하는지() throws {
        // given
        let (state, _) = run([.clipboardLink("https://a.test/x")])

        // when
        let (saving, effects) = run([.cardButtonPressed(id: try #require(state.card?.id), index: 0)], from: state)

        // then: COM-003 값 알림 8초, 규칙 8 담기를 누를 때만 저장(U5-B-04)
        #expect(lines(state.card) == ["! 복사한 링크", "a.test/x · 담기?"])
        #expect(state.card?.buttons.map(\.label) == ["담기", "무시"])
        #expect(state.card?.closeAfterMs == 8000)
        #expect(effects == [.saveText("https://a.test/x")])
        #expect(lines(saving.card) == ["저장 중…"])
    }

    @Test func 무시한링크가있을때_다시복사하면_묻지않는지() throws {
        // given: COM-003 규칙 6
        let (prompt, _) = run([.clipboardLink("https://a.test/x")])
        let (ignored, _) = run([.cardButtonPressed(id: try #require(prompt.card?.id), index: 1)], from: prompt)

        // when
        let (again, effects) = run([.clipboardLink("https://a.test/x")], from: ignored)

        // then
        #expect(again.card == nil)
        #expect(effects.isEmpty)
    }

    @Test func 담기카드가떠있을때_다른링크를복사하면_새링크로바뀌고앞링크는다시묻지않는지() {
        // given: COM-003 규칙 7
        let (first, _) = run([.clipboardLink("https://a.test/1")])

        // when
        let (second, _) = run([.clipboardLink("https://b.test/2")], from: first)
        let (again, _) = run([.clipboardLink("https://a.test/1")], from: second)

        // then
        #expect(lines(second.card) == ["! 복사한 링크", "b.test/2 · 담기?"])
        #expect(again.card == second.card)
    }

    @Test func 카드시간이지났다는소식이예전카드것이면_지금카드를두는지() {
        // given
        let (first, _) = run([.dropFinished(result(saved: 1))])
        let staleId = first.card!.id
        let (second, _) = run([.dropFinished(result(saved: 2))], from: first)

        // when
        let (afterStale, _) = run([.cardExpired(id: staleId)], from: second)
        let (afterCurrent, _) = run([.cardExpired(id: second.card!.id)], from: second)

        // then
        #expect(afterStale.card == second.card)
        #expect(afterCurrent.card == nil)
    }

    @Test func 결과카드가떠있을때_카드에마우스를올리면_내릴때까지닫을시간이없는지() {
        // given: DSK-002 규칙 7
        let (shown, _) = run([.dropFinished(result(saved: 1))])

        // when
        let (hovered, _) = run([.cardHoverChanged(true)], from: shown)
        let (left, _) = run([.cardHoverChanged(false)], from: hovered)

        // then
        #expect(hovered.card?.id == shown.card?.id)
        #expect(hovered.card?.closeAfterMs == nil)
        #expect(left.card == shown.card)
    }

    @Test func 저장안됨카드가떠있을때_마우스를올렸다내려도_저절로닫지않는지() {
        // given: DSK-002 규칙 8
        let (shown, _) = run([.dropFinished(result(failures: [.disconnected]))])

        // when
        let (left, _) = run([.cardHoverChanged(true), .cardHoverChanged(false)], from: shown)

        // then
        #expect(left.card == shown.card)
        #expect(left.card?.closeAfterMs == nil)
    }

    @Test func 담기카드가떠있을때_카드에마우스를올리면_8초그대로인지() {
        // given: COM-003 값. 누르지 않으면 8초 뒤 닫힌다
        let (prompt, _) = run([.clipboardLink("https://a.test/x")])

        // when
        let (hovered, _) = run([.cardHoverChanged(true)], from: prompt)

        // then
        #expect(hovered.card?.closeAfterMs == 8000)
    }

    @Test func 담기를누른채마우스를카드에두었을때_결과카드가뜨면_멈춘채뜨는지() {
        // given: 카드가 그 자리에서 바뀌면 마우스가 다시 들어왔다는 소식이 오지 않는다
        let link = "https://a.test/x"
        let (prompt, _) = run([.clipboardLink(link), .cardHoverChanged(true)])
        let (saving, _) = run([.cardButtonPressed(id: prompt.card!.id, index: 0)], from: prompt)

        // when
        let (saved, _) = run([.dropFinished(result(saved: 1))], from: saving)

        // then
        #expect(saved.card?.title == "✓ 저장됨  1건")
        #expect(saved.card?.closeAfterMs == nil)
    }

    @Test func 마우스를올린카드가사라졌을때_다음결과카드가뜨면_3초뒤닫는지() {
        // given: 카드가 사라지면 마우스가 나갔다는 소식이 오지 않을 수 있다
        let (shown, _) = run([.dropFinished(result(saved: 1)), .cardHoverChanged(true)])
        let (pressed, _) = run([.cardPressed(id: shown.card!.id)], from: shown)

        // when
        let (next, _) = run([.dropFinished(result(saved: 1))], from: pressed)

        // then
        #expect(next.card?.closeAfterMs == 3000)
    }

    @Test func 숨김안내카드가떠있을때_안내가끝나면_카드를거두는지() {
        // given: U9-B-01 (DSK-001 규칙 11)
        let (hiding, _) = run([.hiding])

        // when
        let (ended, _) = run([.hidingEnded], from: hiding)

        // then
        #expect(ended.card == nil)
    }

    @Test func 숨김안내대신다른카드가떠있을때_안내가끝나면_그카드를두는지() {
        // given: ✗ 카드는 저절로 닫지 않는다(DSK-002 규칙 8)
        let (failed, _) = run([.hiding, .dropFinished(result(failures: [.disconnected]))])

        // when
        let (ended, _) = run([.hidingEnded], from: failed)

        // then
        #expect(ended.card == failed.card)
        #expect(ended.card != nil)
    }

    @Test func 첫실행에서켤때시작을켰으면_닫기까지안내카드를두는지() {
        // given / when: DSK-001 규칙 8
        let (state, _) = run([.autostartEnabled])

        // then
        #expect(lines(state.card) == ["컴퓨터 켤 때 시작함", "트레이 메뉴에서 끌 수 있다"])
        #expect(state.card?.buttons.map(\.label) == ["닫기"])
        #expect(state.card?.closeAfterMs == nil)
    }

    @Test func 한시간숨기기를누르면_숨김안내카드를보이는지() {
        // given / when: DSK-001 규칙 11
        let (state, _) = run([.hiding])

        // then
        #expect(lines(state.card) == ["· 두더지 숨김  1시간 뒤 다시 뜸", "  숨긴 동안에도 Ctrl+Shift+G로 빠른 창"])
    }

    @Test func 단축키등록이실패하면_오류카드를8초보이는지() {
        // given / when: DSK-003 규칙 4
        let (state, _) = run([.shortcutFailed("이미 쓰는 중")])

        // then
        #expect(lines(state.card) == ["✗ 단축키를 쓰지 못함", "이미 쓰는 중"])
        #expect(state.card?.closeAfterMs == 8000)
    }

    @Test func 첫실행카드가떠있을때_단축키등록이실패하면_첫실행카드를닫은뒤에보이는지() throws {
        // given: DSK-003 규칙 4. 두 소식은 앱이 켜질 때 한꺼번에 온다
        let (first, _) = run([.autostartEnabled, .shortcutFailed("이미 쓰는 중")])

        // when
        let (closed, _) = run([.cardButtonPressed(id: try #require(first.card?.id), index: 0)], from: first)
        let (expired, _) = run([.cardExpired(id: try #require(closed.card?.id))], from: closed)

        // then
        #expect(first.card?.title == "컴퓨터 켤 때 시작함")
        #expect(lines(closed.card) == ["✗ 단축키를 쓰지 못함", "이미 쓰는 중"])
        #expect(closed.card?.closeAfterMs == 8000)
        #expect(expired.card == nil)
    }

    @Test func 단축키실패가기다릴때_첫실행카드대신다른카드가뜨면_그카드가닫힌뒤에보이는지() throws {
        // given: 첫 실행 카드를 닫지 않고 파일을 놓았다
        let (waiting, _) = run([.autostartEnabled, .shortcutFailed("이미 쓰는 중"), .dragEntered, .dropSaving])

        // when
        let (saved, _) = run([.dropFinished(result(saved: 1))], from: waiting)
        let (closed, _) = run([.cardExpired(id: try #require(saved.card?.id))], from: saved)

        // then
        #expect(saved.card?.title == "✓ 저장됨  1건")
        #expect(closed.card?.title == "✗ 단축키를 쓰지 못함")
    }

    @Test func 단축키실패가기다릴때_숨김안내가끝나면_숨은두더지에띄우지않고다음카드뒤로미루는지() {
        // given: 첫 실행 카드를 둔 채 1시간 숨기기를 눌렀다
        let (hiding, _) = run([.autostartEnabled, .shortcutFailed("이미 쓰는 중"), .hiding])

        // when
        let (hidden, _) = run([.hidingEnded, .statusChanged(nil)], from: hiding)
        let (shown, _) = run([.hoverChanged(true), .hoverChanged(false)], from: hidden)

        // then
        #expect(hidden.card == nil)
        #expect(shown.card?.title == "✗ 단축키를 쓰지 못함")
    }

    @Test func 맥두더지일때_마우스올림과숨김과켤때시작카드가뜨면_맥단축키와메뉴막대로쓰는지() {
        // given: DSK-001 맥 문구, DSK-003 맥 기본 단축키(#331 9·12번)
        let mac = MoleLogic(platform: .mac)
        let status = MoleStatus(itemCount: 34, selectionCount: 2)

        // when
        let (hover, _) = mac.reduce(MoleState(status: status), .hoverChanged(true))
        let (hiding, _) = mac.reduce(MoleState(), .hiding)
        let (autostart, _) = mac.reduce(MoleState(), .autostartEnabled)

        // then
        #expect(lines(hover.card) == ["그렙  자료 34 · 선택 2", "누르기 열기 · ⌃⇧G", "끌어다 놓기 저장"])
        #expect(lines(hiding.card) == ["· 두더지 숨김  1시간 뒤 다시 뜸", "  숨긴 동안에도 ⌃⇧G로 빠른 창"])
        #expect(lines(autostart.card) == ["컴퓨터 켤 때 시작함", "메뉴 막대에서 끌 수 있다"])
    }
}
