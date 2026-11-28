package com.unwrap.grep.feature.terminal.ui

import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.EaseIn
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

// 땅굴 두더지(#234, 디자인 시스템 9절 `Burrow`, 시안 07·08, 모바일 시안 M5). 웹 `web/ui/burrow.tsx`, iOS `TerminalBurrowView`와 같다.

/** 두더지 한 변. 16의 배수. */
internal val BurrowMoleSize: Dp = 48.dp

/** 땅굴 전체 높이(하늘 + 땅). 출력 목록이 맨 아래 줄을 땅굴 위에 두려고 이만큼 띄운다. */
internal val BurrowHeight: Dp = BurrowMoleSize * 1.9f + BurrowMoleSize / 6

/**
 * 입력줄 위 땅 한 줄과 두더지. core가 준 동작(`cue`)은 처음 뜰 때 한 번, 그 뒤로는 `seq`가 바뀔 때만 다시 튼다.
 * 하늘에는 배경을 칠하지 않아 위로 올린 출력이 그 뒤로 비친다. 땅 줄만 불투명하다.
 * 시스템 애니메이션 배율이 0이면 움직이지 않고 기본 모습만 보인다.
 */
@Composable
internal fun TerminalBurrow(cue: TerminalMoleCue?, modifier: Modifier = Modifier, size: Dp = BurrowMoleSize) {
    val scope = rememberCoroutineScope()
    val burrow = remember { BurrowPlayer(scope) }
    val animationsOff = rememberAnimationsOff()

    LaunchedEffect(cue?.seq) {
        val current = cue ?: return@LaunchedEffect
        if (!animationsOff) burrow.play(TerminalBurrowAction.of(current.action))
    }
    // 애니메이션 배율을 바꾸면 다시 시작한다. 꺼져 있으면 하던 동작을 멈추고 깜빡이지 않는다.
    LaunchedEffect(animationsOff) {
        if (animationsOff) burrow.stand() else burrow.blinkLoop()
    }
    // 화면을 벗어나면 땅속에 들어간 채 돌아오지 않게 하던 동작을 멈추고 서 있는 모습으로 둔다.
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_STOP) burrow.stand()
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
            burrow.stand()
        }
    }

    Column(modifier = modifier.fillMaxWidth()) {
        BurrowSky(
            scene = burrow.scene,
            size = size,
            animationsOff = animationsOff,
            onPoke = { if (!animationsOff) burrow.play(TerminalBurrowAction.POKE) },
        )
        BurrowGround(size)
    }
}

/** 장면과 진행 중 동작. 동작 중에는 눈을 깜빡이지 않는다. */
private class BurrowPlayer(private val scope: CoroutineScope) {
    var scene by mutableStateOf(TerminalBurrowScene())
        private set
    private var job: Job? = null
    private var isPlaying = false

    fun play(action: TerminalBurrowAction) {
        job?.cancel()
        val steps = TerminalBurrowScript.steps(action, scene)
        isPlaying = true
        job = scope.launch {
            for (step in steps) {
                if (step.delayMillis > 0) delay(step.delayMillis)
                scene = step.change(scene)
            }
            isPlaying = false
        }
    }

    fun stand() {
        job?.cancel()
        job = null
        isPlaying = false
        scene = TerminalBurrowScene(x = scene.x)
    }

    /** 가만히 서 있으면 가끔 눈을 깜빡인다. */
    suspend fun blinkLoop() {
        while (true) {
            delay(TerminalBurrowScript.BLINK_EVERY_MILLIS)
            if (isPlaying || scene.frame != BurrowFrame.UP || scene.depth != 0 || scene.mark != null) continue
            scene = scene.copy(frame = BurrowFrame.BLINK)
            delay(TerminalBurrowScript.BLINK_FOR_MILLIS)
            // 그사이 동작이 시작됐으면 그 동작의 모습을 건드리지 않는다.
            if (!isPlaying && scene.frame == BurrowFrame.BLINK) scene = scene.copy(frame = BurrowFrame.UP)
        }
    }
}

/** 시스템 "애니메이션 삭제"(애니메이터 배율 0)가 켜졌는지. 중간에 바뀌어도 따른다. */
@Composable
private fun rememberAnimationsOff(): Boolean {
    val resolver = LocalContext.current.contentResolver
    val read = { Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    var off by remember(resolver) { mutableStateOf(read()) }
    DisposableEffect(resolver) {
        val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                off = read()
            }
        }
        resolver.registerContentObserver(Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE), false, observer)
        onDispose { resolver.unregisterContentObserver(observer) }
    }
    return off
}

/** 땅 위(하늘). 배경을 칠하지 않는다. 두더지만 누를 수 있고 나머지 그림은 장식이다. */
@Composable
private fun BurrowSky(scene: TerminalBurrowScene, size: Dp, animationsOff: Boolean, onPoke: () -> Unit) {
    val px = size / 16
    val skyHeight = size * 1.9f
    BoxWithConstraints(
        modifier = Modifier
            .fillMaxWidth()
            .height(skyHeight)
            .clipToBounds(),
    ) {
        val moleX = maxWidth * scene.x.toFloat()
        BurrowMound(scene.mound, px, skyHeight, maxWidth)
        if (scene.dust > 0) {
            key(scene.dust) {
                // 흙 알의 왼쪽 아래 귀퉁이를 두더지 자리 땅에 둔다(CSS와 같다).
                BurrowDust(size, Modifier.offset(x = moleX, y = skyHeight - size / 12))
            }
        }
        scene.mark?.let { mark ->
            val rows = BurrowSprites.mark(mark)
            key(mark) {
                BurrowMarkSprite(
                    rows = rows,
                    px = px,
                    modifier = Modifier.centeredAt(moleX, skyHeight - size * 1.04f - px * rows.size / 2, px * rows[0].length, px * rows.size),
                )
            }
        }
        scene.doc?.let { doc ->
            key(doc) {
                BurrowDocSprite(doc, size, Modifier.centeredAt(moleX, skyHeight - size * 0.25f - px * 2.5f, px * 4, px * 5))
            }
        }
        BurrowMole(scene, size, animationsOff, onPoke, Modifier.centeredAt(moleX, skyHeight - size / 2, size, size))
    }
}

@Composable
private fun BurrowMole(scene: TerminalBurrowScene, size: Dp, animationsOff: Boolean, onPoke: () -> Unit, modifier: Modifier) {
    val sizePx = with(LocalDensity.current) { size.toPx() }
    val depth by animateFloatAsState(
        targetValue = scene.depth.toFloat(),
        animationSpec = if (animationsOff) snap() else tween(280, easing = LinearEasing),
        label = "burrowDepth",
    )
    val shake = remember { Animatable(0f) }
    LaunchedEffect(scene.shakes) {
        if (scene.shakes == 0 || animationsOff) return@LaunchedEffect
        val swing = sizePx / 16
        for (target in listOf(-swing, swing, -swing, swing, -swing, swing, -swing, 0f)) {
            shake.animateTo(target, tween(90, easing = LinearEasing))
        }
    }
    // 끌어 오기 만세: 몸을 조금 들썩인다.
    val cheer = if (scene.cheer && !animationsOff) {
        rememberInfiniteTransition(label = "burrowCheer").animateFloat(
            initialValue = 0f,
            targetValue = -sizePx / 16,
            animationSpec = infiniteRepeatable(tween(250, easing = LinearEasing), RepeatMode.Reverse),
            label = "burrowCheerLift",
        ).value
    } else {
        0f
    }
    Box(
        modifier = modifier
            .offset { IntOffset(shake.value.roundToInt(), 0) }
            .clipToBounds()
            .clickable(
                interactionSource = null,
                indication = null,
                role = Role.Button,
                onClickLabel = "누르면 땅속으로 들어갔다 나온다",
                onClick = onPoke,
            )
            .semantics { contentDescription = "그렙 두더지" },
    ) {
        BurrowPixels(
            rows = BurrowSprites.frame(scene.frame),
            px = size / 16,
            modifier = Modifier.offset { IntOffset(0, (depth * sizePx + cheer).roundToInt()) },
        )
    }
}

/** 땅속을 지나는 흙 둔덕. 나타날 때는 그 자리에, 옮겨 갈 때는 1초 동안 미끄러진다. */
@Composable
private fun BurrowMound(mound: Double?, px: Dp, skyHeight: Dp, width: Dp) {
    val x = remember { Animatable(0f) }
    val shown = remember { BooleanHolder() }
    LaunchedEffect(mound) {
        val target = mound?.toFloat()
        if (target == null) {
            shown.value = false
        } else if (!shown.value) {
            x.snapTo(target)
            shown.value = true
        } else {
            x.animateTo(target, tween(1000, easing = CubicBezierEasing(0.45f, 0f, 0.55f, 1f)))
        }
    }
    if (mound == null) return
    // 처음 나타나는 프레임은 효과가 돌기 전이라 받은 자리에 바로 그린다.
    val drawnX = if (shown.value) x.value else mound.toFloat()
    BurrowPixels(
        rows = BurrowSprites.MOUND,
        px = px,
        modifier = Modifier.centeredAt(width * drawnX, skyHeight - px * 2, px * 16, px * 4),
    )
}

private class BooleanHolder {
    var value = false
}

/** `!`·`?`. 작게 커지며 나타난다. */
@Composable
private fun BurrowMarkSprite(rows: List<String>, px: Dp, modifier: Modifier) {
    val appear = remember { Animatable(0f) }
    LaunchedEffect(Unit) { appear.animateTo(1f, tween(240, easing = EaseOut)) }
    BurrowPixels(
        rows = rows,
        px = px,
        modifier = modifier.graphicsLayer {
            val scale = 0.6f + 0.4f * appear.value
            scaleX = scale
            scaleY = scale
            alpha = appear.value
        },
    )
}

/** 떨어지는 문서(저장)와 던지는 문서(넘기기). */
@Composable
private fun BurrowDocSprite(kind: BurrowDoc, size: Dp, modifier: Modifier) {
    val sizePx = with(LocalDensity.current) { size.toPx() }
    val first = remember { Animatable(0f) }
    val second = remember { Animatable(0f) }
    LaunchedEffect(kind) {
        when (kind) {
            BurrowDoc.FALL -> first.animateTo(1f, tween(420, easing = EaseIn))
            BurrowDoc.FLY -> {
                first.animateTo(1f, tween(300, easing = EaseOut))
                second.animateTo(1f, tween(450, easing = EaseIn))
            }
        }
    }
    BurrowPixels(
        rows = BurrowSprites.DOC,
        px = size / 16,
        modifier = modifier.graphicsLayer {
            when (kind) {
                BurrowDoc.FALL -> {
                    translationY = -sizePx * 1.1f * (1f - first.value)
                    alpha = 0.4f + 0.6f * first.value
                }
                BurrowDoc.FLY -> {
                    // CSS `margin-left: 0.3 × 크기`는 왼쪽 끝 기준이라 문서 가운데는 두더지 자리에서 0.425 × 크기 오른쪽이다.
                    val start = sizePx * 0.425f
                    translationX = start + sizePx * (1.6f * first.value + 2.4f * second.value)
                    translationY = sizePx * (-0.7f * first.value + 0.5f * second.value)
                    alpha = 1f - second.value
                }
            }
        },
    )
}

/** 파고 들어갈 때 튀는 흙 네 알. */
@Composable
private fun BurrowDust(size: Dp, modifier: Modifier) {
    val sizePx = with(LocalDensity.current) { size.toPx() }
    val spread = remember { Animatable(0f) }
    LaunchedEffect(Unit) { spread.animateTo(1f, tween(550, easing = EaseOut)) }
    Box(modifier = modifier) {
        DustDirections.forEach { (dx, dy, dark) ->
            Canvas(
                modifier = Modifier
                    .size(size / 12)
                    .graphicsLayer {
                        translationX = dx * sizePx * spread.value
                        translationY = dy * sizePx * spread.value
                        alpha = 1f - spread.value
                    },
            ) {
                drawRect(if (dark) BurrowSprites.SoilDark else BurrowSprites.Soil)
            }
        }
    }
}

private val DustDirections = listOf(
    Triple(-1.1f, -0.9f, false),
    Triple(-0.6f, -1.3f, true),
    Triple(0.7f, -1.2f, false),
    Triple(1.2f, -0.8f, true),
)

/** 땅 한 줄: 흙 바탕에 짙은 줄무늬와 윗선. */
@Composable
private fun BurrowGround(size: Dp) {
    Canvas(
        modifier = Modifier
            .fillMaxWidth()
            .height(size / 6),
    ) {
        val unit = size.toPx()
        drawRect(BurrowSprites.Soil)
        val stripe = unit / 4
        val gap = unit / 12
        var x = stripe
        while (x < this.size.width) {
            drawRect(BurrowSprites.SoilDark, topLeft = Offset(x, 0f), size = Size(gap, this.size.height))
            x += stripe + gap
        }
        drawRect(BurrowSprites.SoilDark, size = Size(this.size.width, unit / 16))
    }
}

/** 글자 그림 한 장을 칸마다 같은 크기의 사각형으로 그린다. `.`은 빈칸. */
@Composable
private fun BurrowPixels(rows: List<String>, px: Dp, modifier: Modifier = Modifier) {
    val columns = rows.firstOrNull()?.length ?: 0
    Canvas(modifier = modifier.size(px * columns, px * rows.size)) {
        val cell = px.toPx()
        rows.forEachIndexed { y, row ->
            row.forEachIndexed { x, ch ->
                val color = MolePalette[ch] ?: return@forEachIndexed
                drawRect(color, topLeft = Offset(x * cell, y * cell), size = Size(cell, cell))
            }
        }
    }
}

/** 가운데가 (x, y)에 오도록 놓는다. */
private fun Modifier.centeredAt(x: Dp, y: Dp, width: Dp, height: Dp): Modifier =
    offset(x = x - width / 2, y = y - height / 2)

/** 땅굴 그림(웹 `burrow.tsx`의 `FRAMES`·`SPRITES`, iOS `TerminalMoleSprites`와 같다). */
internal object BurrowSprites {
    val Soil = Color(0xFF8A5A3A)
    val SoilDark = Color(0xFF6A4228)

    val MOUND = listOf("......rrrr......", "....rrRrrrrr....", "..rrrrrrrRrrrr..", ".rRrrrrrrrrrrRr.")
    val DOC = listOf("oooo", "owwo", "oqqo", "owwo", "oooo")

    fun mark(mark: BurrowMark): List<String> = when (mark) {
        BurrowMark.BANG -> listOf(".ooo.", ".oyo.", ".oyo.", ".oyo.", ".ooo.", ".oyo.", ".ooo.")
        BurrowMark.ASK -> listOf(".ooo.", "oyyyo", "o.oyo", "..oyo", ".oyo.", ".ooo.", ".oyo.", ".ooo.")
    }

    fun frame(frame: BurrowFrame): List<String> = when (frame) {
        BurrowFrame.UP -> UP
        BurrowFrame.BLINK -> BLINK
        BurrowFrame.CATCH -> CATCH
        BurrowFrame.HOLD -> HOLD
        BurrowFrame.GIVE -> GIVE
    }

    private val UP = listOf(
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.",
        ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    )
    private val BLINK = listOf(
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...ommmmmmmmo...", "..omoomssmoomo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.",
        ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    )
    private val CATCH = listOf(
        "................", "................", "................", ".oo..........oo.", "ohho.oooooo.ohho", "ohhoommmmmmoohho",
        ".ohommmmmmmmoho.", "..ohmommmmomho..", "..ommomssmommo..", "..ommmssssmmmo..", "..ommmmmmmmmmo..", "..ommmmMMmmmmo..",
        "..ommmMMMMmmmo..", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    )
    private val HOLD = listOf(
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..", "..ohhmowwomhho..", ".ohhhmoqqomhhho.",
        ".ommmmowwommmmo.", "..ommmoooommmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    )
    private val GIVE = listOf(
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmomoooo", "..ommmssssmmowwo", "..ohhmmmmmmhoqqo", ".ohhhmmMMmmhowwo",
        ".ommmmMMMMmmoooo", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    )
}
