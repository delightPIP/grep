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

    @Test func 명령격자는_시안M2대로명령전체를명령표차례로담는지() {
        // given / when
        let keys = TerminalCommandKeys.grid

        // then
        #expect(keys.map(\.label) == [
            "담기 _", "최근", "찾기 _", "열기 _", "찾아두기 _", "고르기 _",
            "넘기기", "묶음 _", "고치기 _", "버리기 _", "되살리기 _", "휴지통",
            "휴지통 비우기", "가져오기", "연결", "로그아웃", "도움말", "설명 _",
        ])
        #expect(keys.first { $0.label == "넘기기" }?.desc == "공유 · 복사")
    }

    @Test func 밑줄명령은_입력줄에찍기만하고나머지는바로실행하는지() {
        // given
        let keys = TerminalCommandKeys.grid

        // when
        let staged = keys.filter { !$0.submitsImmediately }.map(\.command)
        let submitted = keys.filter(\.submitsImmediately).map(\.command)

        // then
        #expect(staged == ["담기 ", "찾기 ", "열기 ", "찾아두기 ", "고르기 ", "묶음 ", "고치기 ", "버리기 ", "되살리기 ", "설명 "])
        #expect(submitted == ["최근", "넘기기", "휴지통", "휴지통 비우기", "가져오기", "연결", "로그아웃", "도움말"])
    }
}
