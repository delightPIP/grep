@testable import FeatureShareUI
import Testing

/// 공유 시트 상태별 문구와 자동 닫힘(#216, MShareSheet·IosShareStates I1).
struct ShareSheetStateTests {
    @Test func 저장했을때_제목과출처를보이고2초뒤닫히는지() {
        // given
        let state = ShareSheetState.saved(title: "고양이 키우는 법", source: "example.com")

        // when / then
        #expect(state.headline == "저장됨")
        #expect(state.lines == ["고양이 키우는 법", "example.com · 방금"])
        #expect(state.autoCloses)
        #expect(state.footer == "→ 2초 뒤 닫힘 · 시트에 손대면 멈춤")
    }

    @Test func 이미저장된자료면_번호를알리고자동으로닫지않는지() {
        // given
        let state = ShareSheetState.alreadySaved(number: 30)

        // when / then
        #expect(state.headline == "이미 저장됨 → 30번 (새로 만들지 않음)")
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
        #expect(state.headline == "저장 안 됨: 로그인 필요")
        #expect(state.lines == ["그렙 앱에서 먼저 로그인해야 저장됨. 공유한 링크는 저장하지 않음"])
        #expect(!state.autoCloses)
        #expect(state.footer == "→ 닫기를 누를 때까지 열림")
        #expect(state.isFailure)
    }

    @Test func 연결이없을때_대기건수를보이고2초뒤닫히는지() {
        // given
        let state = ShareSheetState.queued(count: 1)

        // when / then
        #expect(state.headline == "올리기 대기 1건")
        #expect(state.lines == ["연결되면 올림. 앱을 닫아도 이어짐"])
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
}
