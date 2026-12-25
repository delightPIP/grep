package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import org.junit.Assert.assertEquals
import org.junit.Test

/** `설명 <명령>` 한 줄(U15-A-04). 글은 웹 `ABOUT_TEXT`, iOS `aboutDescription`과 같다. */
class TerminalAboutLineTest {
    @Test
    fun 설명줄을디코드하면_명령17개모두이름과웹과같은글이나오는지() {
        // given
        val expected = mapOf(
            "keep" to "담기  링크·글 저장  예: 담기 https://…",
            "recent" to "최근  최근 자료 목록  예: 최근",
            "seek" to "찾기  검색어·#태그 검색  예: 찾기 결제 #sdk",
            "pick" to "고르기  번호로 자료 선택  예: 고르기 131 140",
            "handoff" to "넘기기  선택한 자료를 AI 도구용 글로 복사  예: 넘기기",
            "guide" to "도움말  전체 명령 목록  예: 도움말",
            "about" to "설명  명령 사용법 안내  예: 설명 찾기",
            "signOut" to "로그아웃  이 기기의 세션 종료  예: 로그아웃",
            "revise" to "고치기  제목·요약 수정, 태그 지우기  예: 고치기 131 -#위젯",
            "drop" to "버리기  자료를 휴지통으로  예: 버리기 131, 버리기 1-8",
            "revive" to "되살리기  휴지통에서 돌리기  예: 되살리기 131",
            "bin" to "휴지통  휴지통 목록·비우기  예: 휴지통, 휴지통 비우기",
            "pack" to "묶음  선택한 자료를 묶음에 넣기·보기  예: 묶음 결제조사",
            "peek" to "열기  자료 하나 자세히 보기  예: 열기 131",
            "gather" to "찾아두기  검색어를 저장해 자료 모으기  예: 찾아두기 텀블러 캠페인",
            "bring" to "가져오기  북마크 파일의 링크 한 번에 저장  예: 가져오기",
            "plug" to "연결  AI 도구 연결 주소·목록  예: 연결, 연결 끊기 1",
        )
        val lines = expected.keys.joinToString(",") { """{"kind":"about","command":"$it"}""" }

        // when
        val state = decodeTerminalState(
            """{"limits":{"handoffInstant":5,"handoffFirstPage":10,"importMax":200,"uploadMaxMegabytes":20},"lines":[$lines]}""",
        )

        // then
        val shown = state.blocks.single().entries.map { it as TerminalEntryUi.TextLine }.map { it.emphasis + it.tail }
        assertEquals(expected.values.toList(), shown)
    }
}
