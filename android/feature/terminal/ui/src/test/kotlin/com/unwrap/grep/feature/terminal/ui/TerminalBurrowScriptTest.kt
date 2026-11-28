package com.unwrap.grep.feature.terminal.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

class TerminalBurrowScriptTest {
    private fun scenes(action: TerminalBurrowAction, from: TerminalBurrowScene = TerminalBurrowScene(), random: () -> Double = { 0.5 }) =
        TerminalBurrowScript.scenes(action, from, random)

    @Test
    fun 왼쪽에서찾기를틀면_오른쪽으로파고가서문서를들고나왔다가다시서는지() {
        // given & when
        val scenes = scenes(TerminalBurrowAction.SEEK, TerminalBurrowScene(x = TerminalBurrowScript.SEEK_LEFT))

        // then
        assertTrue(scenes.any { it.depth == 1 })
        assertTrue(scenes.any { it.frame == BurrowFrame.HOLD && it.mark == BurrowMark.BANG })
        val last = scenes.last()
        assertEquals(TerminalBurrowScript.SEEK_RIGHT, last.x, 0.0)
        assertEquals(BurrowFrame.UP, last.frame)
        assertEquals(0, last.depth)
        assertNull(last.mark)
    }

    @Test
    fun 오른쪽에서찾기를틀면_왼쪽으로가는지() {
        // given & when
        val last = scenes(TerminalBurrowAction.SEEK, TerminalBurrowScene(x = TerminalBurrowScript.SEEK_RIGHT)).last()

        // then
        assertEquals(TerminalBurrowScript.SEEK_LEFT, last.x, 0.0)
    }

    @Test
    fun 저장을틀면_가운데로나와문서를받아묻고다시서는지() {
        // given & when
        val scenes = scenes(TerminalBurrowAction.SAVE)

        // then
        assertTrue(scenes.any { it.doc == BurrowDoc.FALL })
        assertTrue(scenes.any { it.frame == BurrowFrame.HOLD })
        val last = scenes.last()
        assertEquals(TerminalBurrowScript.CENTER, last.x, 0.0)
        assertEquals(0, last.depth)
        assertNull(last.doc)
    }

    @Test
    fun 넘기기를틀면_문서를오른쪽으로던지고빈손으로서는지() {
        // given & when
        val scenes = scenes(TerminalBurrowAction.HANDOFF)

        // then
        assertTrue(scenes.any { it.frame == BurrowFrame.GIVE })
        assertTrue(scenes.any { it.doc == BurrowDoc.FLY })
        assertNull(scenes.last().doc)
    }

    @Test
    fun 틀림을틀면_물음표와고개젓기를했다가멈추는지() {
        // given & when
        val scenes = scenes(TerminalBurrowAction.ERROR)

        // then
        assertTrue(scenes.any { it.shake && it.mark == BurrowMark.ASK })
        assertFalse(scenes.last().shake)
        assertNull(scenes.last().mark)
    }

    @Test
    fun 틀림이잇달아오면_고개젓기차례번호가매번느는지() {
        // given
        val first = scenes(TerminalBurrowAction.ERROR).last()

        // when
        val second = scenes(TerminalBurrowAction.ERROR, first).last()

        // then
        assertEquals(1, first.shakes)
        assertEquals(2, second.shakes)
    }

    @Test
    fun 가운데에서끌어오기를틀면_자리를옮기지않고만세하는지() {
        // given & when
        val scenes = scenes(TerminalBurrowAction.DRAGOVER, TerminalBurrowScene(x = TerminalBurrowScript.CENTER))

        // then
        assertTrue(scenes.all { it.depth == 0 })
        assertEquals(BurrowFrame.CATCH, scenes.last().frame)
        assertTrue(scenes.last().cheer)
    }

    @Test
    fun 누르면_지금자리에서충분히떨어진곳에서나오는지() {
        // given
        val start = TerminalBurrowScene(x = 0.5)
        val rolls = ArrayDeque(listOf(0.5, 0.45, 0.9))

        // when
        val landed = scenes(TerminalBurrowAction.POKE, start) { rolls.removeFirst() }.last()

        // then
        assertTrue(abs(landed.x - start.x) >= TerminalBurrowScript.POKE_MIN_JUMP)
        assertEquals(0, landed.depth)
    }

    @Test
    fun 누를때스무번모두가까우면_반대쪽끝으로나오는지() {
        // given & when
        val landed = scenes(TerminalBurrowAction.POKE, TerminalBurrowScene(x = 0.2)) { 0.125 }.last()

        // then
        assertEquals(TerminalBurrowScript.SEEK_RIGHT, landed.x, 0.0)
    }

    @Test
    fun 어떤동작이든_첫단계는앞동작의흔적을지우는지() {
        // given
        val messy = TerminalBurrowScene(depth = 1, mound = 0.3, mark = BurrowMark.ASK, doc = BurrowDoc.FLY, shake = true, cheer = true)

        // when
        val first = TerminalBurrowScript.steps(TerminalBurrowAction.IDLE, messy).first().change(messy)

        // then
        assertEquals(TerminalBurrowScene(), first.copy(x = TerminalBurrowScript.SEEK_LEFT))
    }
}
