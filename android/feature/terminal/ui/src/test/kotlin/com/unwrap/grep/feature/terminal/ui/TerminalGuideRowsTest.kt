package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Test

/** `도움말` 목록(U15-A-03, 명령어 설명서 2절). */
class TerminalGuideRowsTest {
    @Test
    fun 도움말목록을보면_명령어설명서2절과같은18줄이같은차례인지() {
        // given / when
        val rows = TerminalFormat.guideRows.map { listOf(it.korean, it.english, it.description) }

        // then
        assertEquals(
            listOf(
                listOf("담기", "keep", "자료 저장"),
                listOf("최근", "recent", "최근 자료 목록"),
                listOf("찾기", "seek", "검색"),
                listOf("열기", "peek", "자료 자세히 보기"),
                listOf("찾아두기", "gather", "검색어 저장"),
                listOf("고르기", "pick", "번호로 선택"),
                listOf("넘기기", "handoff", "AI 도구용 글 복사"),
                listOf("묶음", "pack", "선택에 이름 붙이기"),
                listOf("고치기", "revise", "제목·요약 수정"),
                listOf("버리기", "drop", "삭제"),
                listOf("되살리기", "revive", "휴지통에서 돌리기"),
                listOf("휴지통", "bin", "휴지통 목록"),
                listOf("휴지통 비우기", "bin empty", "휴지통 영구 삭제"),
                listOf("가져오기", "bring", "북마크 파일 가져오기"),
                listOf("연결", "plug", "AI 도구 연결"),
                listOf("로그아웃", "signout", "로그아웃"),
                listOf("도움말", "guide", "명령 목록"),
                listOf("설명", "about", "명령 설명"),
            ),
            rows,
        )
    }
}
