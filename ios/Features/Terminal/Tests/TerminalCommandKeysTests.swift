@testable import FeatureTerminalUI
import Testing

/// 아래쪽 명령 버튼과 명령 격자(#205, PRD US-7, 시안 M1 `MCommandBar`·M2 `MobileKeys`, MOB-001·002).
struct TerminalCommandKeysTests {
    @Test func 아래쪽명령버튼은_시안M1대로최근찾기고르기인지() {
        // given / when
        let keys = TerminalCommandKeys.compact

        // then
        #expect(keys.map(\.label) == ["최근", "찾기 _", "고르기 _"])
    }

    @Test func 명령격자는_시안M2대로여섯칸과설명인지() {
        // given / when
        let keys = TerminalCommandKeys.grid

        // then
        #expect(keys.map(\.label) == ["최근", "찾기 _", "고르기 _", "넘기기", "묶음 _", "도움말"])
        #expect(keys.map(\.desc) == ["바로 실행", "검색어 치기", "번호 치기", "공유 · 복사", "이름 치기", "바로 실행"])
    }

    @Test func 밑줄명령은_입력줄에찍기만하고나머지는바로실행하는지() {
        // given
        let keys = TerminalCommandKeys.grid

        // when
        let staged = keys.filter { !$0.submitsImmediately }.map(\.command)
        let submitted = keys.filter(\.submitsImmediately).map(\.command)

        // then
        #expect(staged == ["찾기 ", "고르기 ", "묶음 "])
        #expect(submitted == ["최근", "넘기기", "도움말"])
    }
}
