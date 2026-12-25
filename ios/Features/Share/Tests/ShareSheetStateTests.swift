@testable import FeatureShareUI
import Testing

/// 공유 시트 상태별 문구와 자동 닫힘(#216, MShareSheet·IosShareStates I1).
struct ShareSheetStateTests {
    @Test func 저장했을때_번호와요약생성중을보이고2초뒤닫히는지() {
        // given
        let state = ShareSheetState.saved(number: 131)

        // when / then
        #expect(state.headline == "저장됨 → 131번")
        #expect(state.lines == ["요약 생성 중"])
        #expect(state.autoCloses)
        #expect(state.footer == "→ 2초 뒤 닫힘 · 시트에 손대면 멈춤")
    }

    @Test func 이미저장된자료면_번호를알리고자동으로닫지않는지() {
        // given
        let state = ShareSheetState.alreadySaved(number: 30)

        // when / then
        #expect(state.headline == "이미 저장됨 → 30번")
        #expect(!state.autoCloses)
        #expect(state.footer == nil)
    }

    @Test func 여러건을저장했을때_건수와종류를보이는지() {
        // given
        let state = ShareSheetState.savedMany(count: 3, breakdown: "이미지 2 · PDF 1")

        // when / then
        #expect(state.headline == "저장됨 3건")
        #expect(state.lines == ["이미지 2 · PDF 1"])
        #expect(state.autoCloses)
    }

    @Test func 로그인하지않았을때_저장하지않았다고알리고닫기까지열어두는지() {
        // given
        let state = ShareSheetState.loginRequired

        // when / then
        #expect(state.headline == "저장 안 됨: 로그인 안 됨")
        #expect(state.lines == ["그렙 앱에서 로그인"])
        #expect(!state.autoCloses)
        #expect(state.footer == "→ 닫기를 누를 때까지 열림")
        #expect(state.isFailure)
    }

    @Test func 연결이없을때_대기건수를보이고2초뒤닫히는지() {
        // given
        let state = ShareSheetState.queued(count: 1)

        // when / then
        #expect(state.headline == "올리기 대기 1건")
        #expect(state.lines == ["연결되면 올림"])
        #expect(state.autoCloses)
    }

    @Test func 받지않는형식이면_저장안됨으로남기는지() {
        // given
        let state = ShareSheetState.rejected

        // when / then
        #expect(state.headline == "저장 안 됨: 받지 않는 형식이거나 너무 큼")
        #expect(!state.autoCloses)
        #expect(state.isFailure)
    }

    @Test(arguments: [
        (ShareRejection.unsupportedFormat(fileExtension: "zip"), "저장 안 됨: 받지 않는 형식 (.zip)"),
        (.tooLarge(fileName: "a.pdf", bytes: 25_165_824), "저장 안 됨: 20MB 넘음 (a.pdf · 24MB)"),
        (.tooLarge(fileName: "a.pdf", bytes: 20_971_521), "저장 안 됨: 20MB 넘음 (a.pdf · 20.1MB)"),
        (.textTooLarge(bytes: 2_306_867, limitMegabytes: 2), "저장 안 됨: 2MB 넘음 (글 · 2.2MB)"),
    ])
    func 형식이나크기로거절됐을때_시트를만들면_이유별정책문구를보이는지(reason: ShareRejection, headline: String) {
        // given / when
        let state = ShareSheetState.allRejected([reason])

        // then: COM-004·COM-005 사용자 문구
        #expect(state.headline == headline)
    }

    @Test func 이유를아는거절일때_시트를만들면_실패로표시하고닫기까지열어두는지() {
        // given / when
        let state = ShareSheetState.allRejected([.unsupportedFormat(fileExtension: "zip")])

        // then
        #expect(state.symbol == "✗")
        #expect(state.isFailure)
        #expect(!state.autoCloses)
        #expect(state.lines.isEmpty)
        #expect(state.footer == nil)
    }

    @Test func 여러건이서로다른이유로모두거절됐을때_시트를만들면_같은문구는한번만받은순서대로잇는지() {
        // given
        let reasons: [ShareRejection] = [
            .unsupportedFormat(fileExtension: "gif"),
            .tooLarge(fileName: "a.pdf", bytes: 25_165_824),
            .unsupportedFormat(fileExtension: "gif"),
        ]

        // when
        let state = ShareSheetState.allRejected(reasons)

        // then
        #expect(state.headline == "저장 안 됨: 받지 않는 형식 (.gif) · 20MB 넘음 (a.pdf · 24MB)")
    }

    @Test func 거절이유를모를때_시트를만들면_이유없는거절로남기는지() {
        // given / when
        let state = ShareSheetState.allRejected([])

        // then
        #expect(state == .rejected)
    }

    @Test func 링크만받아저장했을때_본문못가져옴줄을함께보이는지() {
        // given
        let state = ShareSheetState.saved(number: 131, linkOnly: true)

        // when / then
        #expect(state.headline == "저장됨 → 131번")
        #expect(state.lines == ["! 본문 못 가져옴: 공유된 것이 링크뿐"])
        #expect(state.autoCloses)
    }

    @Test func 이미저장됨과실패가섞였을때_여러건결과를세면_저장된종류만세고이미저장됨과실패는따로세는지() {
        // given
        let results: [ShareManyResult] = [.saved(kind: "이미지"), .saved(kind: "이미지"), .saved(kind: "PDF"), .alreadySaved, .failed]

        // when
        let state = ShareSheetState.many(results)

        // then
        #expect(state == .savedMany(count: 3, breakdown: "이미지 2 · PDF 1 · 이미 저장됨 1건 · 실패 1건"))
    }

    @Test func 여러건이모두이미저장됐을때_시트를만들면_이미저장됨건수를제목으로쓰고2초뒤닫히는지() {
        // given / when
        let state = ShareSheetState.many([.alreadySaved, .alreadySaved])

        // then: MOB-003 사용자 문구 `✓ 이미 저장됨 N건`
        #expect(state.symbol == "✓")
        #expect(state.headline == "이미 저장됨 2건")
        #expect(state.lines.isEmpty)
        #expect(state.autoCloses)
        #expect(!state.isFailure)
    }

    @Test func 이미저장됨에실패가섞였을때_시트를만들면_저장됨0건과건수를그대로보이는지() {
        // given / when
        let state = ShareSheetState.many([.alreadySaved, .failed])

        // then
        #expect(state == .savedMany(count: 0, breakdown: "이미 저장됨 1건 · 실패 1건"))
    }

    @Test(arguments: [
        (ShareSheetState.saved(number: 131), ["요약 생성 중", "! 일부 첨부를 읽지 못함"]),
        (.savedMany(count: 2, breakdown: "이미지 2"), ["이미지 2", "! 일부 첨부를 읽지 못함"]),
        (.alreadySaved(number: 30), ["! 일부 첨부를 읽지 못함"]),
        (.queued(count: 1), ["연결되면 올림", "! 일부 첨부를 읽지 못함"]),
        (.rejected, ["! 일부 첨부를 읽지 못함"]),
    ])
    func 첨부일부를읽지못했을때_본문줄을만들면_읽지못했다는줄을덧붙이는지(state: ShareSheetState, expected: [String]) {
        // given / when
        let lines = state.lines(hasUnreadable: true)

        // then: MOB-003 사용자 문구
        #expect(lines == expected)
    }

    @Test(arguments: [ShareSheetState.saving, .loginRequired, .unreadable])
    func 저장을시도하지않은상태일때_본문줄을만들면_읽지못했다는줄을붙이지않는지(state: ShareSheetState) {
        // given / when
        let lines = state.lines(hasUnreadable: true)

        // then
        #expect(lines == state.lines)
    }

    @Test func 첨부를모두읽었을때_본문줄을만들면_원래줄그대로인지() {
        // given
        let state = ShareSheetState.saved(number: 131)

        // when
        let lines = state.lines(hasUnreadable: false)

        // then
        #expect(lines == ["요약 생성 중"])
    }

    @Test func 상태마다_정책의앞기호를붙이는지() {
        // given / when / then
        #expect(ShareSheetState.saved(number: 1).symbol == "✓")
        #expect(ShareSheetState.savedMany(count: 2, breakdown: "").symbol == "✓")
        #expect(ShareSheetState.alreadySaved(number: 3).symbol == "!")
        #expect(ShareSheetState.loginRequired.symbol == "✗")
        #expect(ShareSheetState.rejected.symbol == "✗")
        #expect(ShareSheetState.queued(count: 1).symbol == "·")
        #expect(ShareSheetState.saving.symbol == nil)
    }

    @Test func 휴지통에있는자료면_정책문구대로번호와되살리기를보이는지() {
        // given
        let state = ShareSheetState.inTrash(number: 9)

        // when / then
        #expect(state.headline == "휴지통에 있음 → 9번. 되살리기 9")
        #expect(!state.autoCloses)
    }
}
