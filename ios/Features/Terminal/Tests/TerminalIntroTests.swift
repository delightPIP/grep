import FeatureTerminalAdapter
import FeatureTerminalInterface
import FeatureTerminalUI
import GrepCore
import Testing

/// 출력 맨 위 터미널 머리(두더지·한 문장·표어, `· 자료 N건`, `· 명령 전체: 도움말`). COM-009 규칙 5, 웹 `TerminalIntro`.
/// 0건 첫 화면(`welcome` 줄)일 때만 빼고 늘 보인다.
struct TerminalIntroTests {
    @Test func 출력이아직없을때_매핑하면_머리를보이는지() {
        // given / when
        let presentation = TerminalStateMapper.map(TerminalViewState(itemCount: 12))

        // then
        #expect(presentation.showsIntro)
        #expect(presentation.itemCountLine == "자료 12건")
    }

    @Test func 명령을친뒤에도_매핑하면_머리를그대로보이는지() {
        // given
        let state = TerminalViewState(itemCount: 12, lines: [.prompt(text: "최근"), .recentList(items: [], hasMore: false)])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.showsIntro)
    }

    @Test func 자료0건첫화면일때_매핑하면_머리를빼는지() {
        // given
        let state = TerminalViewState(itemCount: 0, lines: [.welcome])

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(!presentation.showsIntro)
    }
}
