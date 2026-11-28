package com.unwrap.grep.feature.terminal.ui

import kotlin.math.abs
import kotlin.random.Random

// 땅굴 두더지의 동작 차례(#234). 웹 `web/ui/burrow.tsx`의 `stepsFor`·`dig`·`popAt`·RESET을 지연 시간까지 옮겼다
// (iOS `TerminalBurrowScript.swift`와 같다). 화면 그리기와 떼어 두어 차례만 단위 테스트한다.

/** 일곱 동작. 끌어 오기·누르기·기본은 뷰가 스스로 정하고, 나머지는 core가 `mole`로 넘긴다. */
internal enum class TerminalBurrowAction {
    IDLE,
    SEEK,
    DRAGOVER,
    SAVE,
    HANDOFF,
    ERROR,
    POKE,
    ;

    companion object {
        fun of(cue: TerminalMoleAction): TerminalBurrowAction = when (cue) {
            TerminalMoleAction.SEEK -> SEEK
            TerminalMoleAction.SAVE -> SAVE
            TerminalMoleAction.HANDOFF -> HANDOFF
            TerminalMoleAction.ERROR -> ERROR
        }
    }
}

internal enum class BurrowFrame { UP, BLINK, CATCH, HOLD, GIVE }

internal enum class BurrowMark { BANG, ASK }

internal enum class BurrowDoc { FALL, FLY }

/** 땅굴 한 칸의 지금 모습. */
internal data class TerminalBurrowScene(
    /** 땅 위 가로 위치(0~1). */
    val x: Double = TerminalBurrowScript.SEEK_LEFT,
    /** 0이면 땅 위, 1이면 땅속. */
    val depth: Int = 0,
    val frame: BurrowFrame = BurrowFrame.UP,
    /** 땅속을 지나는 흙 둔덕의 가로 위치. 없으면 null. */
    val mound: Double? = null,
    val mark: BurrowMark? = null,
    val doc: BurrowDoc? = null,
    /** 흙 튀김을 다시 틀 때마다 1씩 는다. */
    val dust: Int = 0,
    val shake: Boolean = false,
    /** 고개 젓기를 틀 때마다 1씩 는다. 틀림이 잇달아 와도 다시 젓게 한다. */
    val shakes: Int = 0,
    val cheer: Boolean = false,
)

/** `delayMillis`를 기다린 뒤 장면을 바꾼다. */
internal class TerminalBurrowStep(
    val delayMillis: Long,
    val change: (TerminalBurrowScene) -> TerminalBurrowScene,
)

internal object TerminalBurrowScript {
    const val CENTER = 0.5
    const val SEEK_LEFT = 0.14
    const val SEEK_RIGHT = 0.86

    /** 누르면 지금 자리에서 이만큼은 떨어진 곳에서 나온다. */
    const val POKE_MIN_JUMP = 0.3
    const val BLINK_EVERY_MILLIS = 3400L
    const val BLINK_FOR_MILLIS = 140L
    private const val POKE_TRIES = 20

    /** 동작 하나의 차례. 맨 앞은 늘 앞 동작의 흔적을 지우는 단계다. */
    fun steps(
        action: TerminalBurrowAction,
        from: TerminalBurrowScene,
        random: () -> Double = { Random.nextDouble() },
    ): List<TerminalBurrowStep> = listOf(reset) + actionSteps(action, from, random)

    /** 차례를 모두 밟았을 때의 장면들(테스트용). 시작 장면은 넣지 않는다. */
    fun scenes(
        action: TerminalBurrowAction,
        from: TerminalBurrowScene,
        random: () -> Double = { Random.nextDouble() },
    ): List<TerminalBurrowScene> {
        var current = from
        return steps(action, from, random).map { step ->
            current = step.change(current)
            current
        }
    }

    private val reset = step(0) { it.copy(doc = null, mound = null, shake = false, mark = null, cheer = false, depth = 0) }

    private fun actionSteps(
        action: TerminalBurrowAction,
        scene: TerminalBurrowScene,
        random: () -> Double,
    ): List<TerminalBurrowStep> = when (action) {
        TerminalBurrowAction.SEEK -> {
            val target = if (scene.x < CENTER) SEEK_RIGHT else SEEK_LEFT
            dig(scene.x, target) + listOf(
                step(320) { it.copy(frame = BurrowFrame.HOLD, mark = BurrowMark.BANG) },
                step(1100) { it.copy(frame = BurrowFrame.UP, mark = null) },
            )
        }
        TerminalBurrowAction.DRAGOVER ->
            if (isAtCenter(scene)) {
                listOf(step(0) { it.copy(frame = BurrowFrame.CATCH, cheer = true) })
            } else {
                pop(CENTER, BurrowFrame.CATCH) + step(0) { it.copy(cheer = true) }
            }
        TerminalBurrowAction.SAVE -> {
            val lead = if (isAtCenter(scene)) listOf(step(0) { it.copy(frame = BurrowFrame.CATCH) }) else pop(CENTER, BurrowFrame.CATCH)
            lead + listOf(
                step(200) { it.copy(doc = BurrowDoc.FALL, cheer = false) },
                step(420) { it.copy(doc = null, frame = BurrowFrame.HOLD) },
                step(500) { it.copy(frame = BurrowFrame.BLINK) },
                step(120) { it.copy(depth = 1, dust = it.dust + 1) },
                step(520) { it.copy(frame = BurrowFrame.UP) },
                step(80) { it.copy(depth = 0) },
            )
        }
        TerminalBurrowAction.HANDOFF -> listOf(
            step(0) { it.copy(frame = BurrowFrame.GIVE) },
            step(260) { it.copy(doc = BurrowDoc.FLY, frame = BurrowFrame.UP) },
            step(760) { it.copy(doc = null) },
        )
        TerminalBurrowAction.ERROR -> listOf(
            step(0) { it.copy(frame = BurrowFrame.BLINK, mark = BurrowMark.ASK, shake = true, shakes = it.shakes + 1) },
            step(760) { it.copy(shake = false, mark = null, frame = BurrowFrame.UP) },
        )
        TerminalBurrowAction.POKE -> dig(scene.x, pokeTarget(scene.x, random))
        TerminalBurrowAction.IDLE -> listOf(step(0) { it.copy(frame = BurrowFrame.UP) })
    }

    /** 파고 들어가 땅속으로 target까지 가서 나온다. */
    private fun dig(from: Double, target: Double): List<TerminalBurrowStep> = listOf(
        step(0) { it.copy(frame = BurrowFrame.BLINK, cheer = false, mark = null) },
        step(120) { it.copy(depth = 1, dust = it.dust + 1) },
        step(320) { it.copy(mound = from) },
        step(60) { it.copy(mound = target) },
        step(1050) { it.copy(x = target, mound = null, frame = BurrowFrame.UP) },
        step(40) { it.copy(depth = 0) },
    )

    /** 쏙 들어갔다 x에서 나온다. */
    private fun pop(x: Double, frame: BurrowFrame): List<TerminalBurrowStep> = listOf(
        step(0) { it.copy(depth = 1, mark = null) },
        step(280) { it.copy(x = x, frame = frame) },
        step(40) { it.copy(depth = 0) },
    )

    /** 지금 자리에서 `POKE_MIN_JUMP` 이상 떨어진 곳. 운 나쁘게 계속 가까우면 반대쪽 끝으로 간다. */
    private fun pokeTarget(x: Double, random: () -> Double): Double {
        repeat(POKE_TRIES) {
            val next = 0.1 + random() * 0.8
            if (abs(next - x) >= POKE_MIN_JUMP) return next
        }
        return if (x < CENTER) SEEK_RIGHT else SEEK_LEFT
    }

    private fun isAtCenter(scene: TerminalBurrowScene): Boolean = scene.depth == 0 && abs(scene.x - CENTER) < 0.02

    private fun step(delayMillis: Long, change: (TerminalBurrowScene) -> TerminalBurrowScene) =
        TerminalBurrowStep(delayMillis, change)
}
