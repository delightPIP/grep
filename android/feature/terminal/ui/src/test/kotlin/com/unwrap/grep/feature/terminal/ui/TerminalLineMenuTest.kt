package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TerminalLineMenuTest {
    private fun row(number: Int, picked: Boolean = false) = TerminalItemRowUi(
        number = number, title = "자료 $number", meta = "", summary = null, summaryIsWarning = false,
        matchLabel = null, tags = emptyList(), isPicked = picked,
    )

    private fun block(prompt: String, vararg entries: TerminalEntryUi) = TerminalBlockUi(prompt, prompt, false, entries.toList())

    @Test
    fun 아무것도고르지않았을때_메뉴를열면_열기고르기이것만넘기기묶음버리기차례인지() {
        // given & when
        val actions = lineMenuActions(row(7), selection = emptySet())

        // then
        assertEquals(listOf("열기", "고르기", "이것만 넘기기", "묶음", "버리기"), actions.map { it.label })
        assertEquals(listOf("열기 7", "고르기 7", "넘기기", null, "버리기 7"), actions.map { it.command })
        assertTrue(actions.single { it.label == "이것만 넘기기" }.afterPick)
    }

    @Test
    fun 다른자료가이미골라져있을때_메뉴를열면_이것만넘기기를빼서그선택을지키는지() {
        // given & when
        val labels = lineMenuActions(row(7), selection = setOf(3)).map { it.label }

        // then
        assertEquals(listOf("열기", "고르기", "묶음", "버리기"), labels)
    }

    @Test
    fun 이미고른자료일때_메뉴를열면_고르기빼기이고이어보낼고르기가없는지() {
        // given & when
        val actions = lineMenuActions(row(7, picked = true), selection = setOf(7))

        // then
        assertEquals("고르기 빼기 7", actions[1].command)
        assertTrue(actions.none { it.afterPick })
    }

    @Test
    fun 고르기뒤에이을명령이있을때_선택에들어오면_그명령을보내는지() {
        // given
        val followUp = PickFollowUp(7, "넘기기")
        val waiting = TerminalUiState(blocks = listOf(block("고르기 7")))
        val picked = TerminalUiState(selection = listOf(TerminalItemRefUi(7, "자료 7")))

        // when & then
        assertEquals(PickFollowUp.WAIT, followUp.next(waiting))
        assertEquals("넘기기", followUp.next(picked))
    }

    @Test
    fun 고르기가실패해블록이끝났을때_다음을물으면_이을명령을버리는지() {
        // given
        val failed = TerminalUiState(
            blocks = listOf(block("고르기 7", TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "없는 번호: 7"))),
        )

        // when & then
        assertNull(PickFollowUp(7, "묶음 발표").next(failed))
    }

    @Test
    fun 고르기결과전에다른명령을쳤을때_다음을물으면_이을명령을버리는지() {
        // given: 메뉴를 열 때 있던 블록 a, 고르기 블록, 그 뒤 사용자가 친 명령
        val old = TerminalBlockUi("a", "고르기 7", false, listOf(TerminalEntryUi.TextLine(TerminalTone.OK, "✓", "고름")))
        val followUp = PickFollowUp(7, "넘기기", seenBlockIds = setOf("a"))
        val pick = TerminalBlockUi("b", "고르기 7", false, emptyList())
        val typed = TerminalBlockUi("c", "찾기 결제", false, emptyList())
        val pickedLater = TerminalUiState(blocks = listOf(old, pick, typed), selection = listOf(TerminalItemRefUi(7, "자료 7")))

        // when & then: 예전 `고르기 7` 블록으로 판단하지 않고, 뒤에 친 명령이 있으면 넘기기를 보내지 않는다
        assertEquals(PickFollowUp.WAIT, followUp.next(TerminalUiState(blocks = listOf(old))))
        assertEquals(PickFollowUp.WAIT, followUp.next(TerminalUiState(blocks = listOf(old, pick))))
        assertNull(followUp.next(TerminalUiState(blocks = listOf(old, pick, typed))))
        assertNull(followUp.next(pickedLater))
    }
}
