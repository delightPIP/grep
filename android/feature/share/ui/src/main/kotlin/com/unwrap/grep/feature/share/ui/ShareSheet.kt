package com.unwrap.grep.feature.share.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// 공유 받기 결과 시트(#227, 시안 M4 `MShareSheet`, ADR-AND-001, MOB-003). 묻지 않고 저장하고, 저장되거나 대기열에 넣으면 2초 뒤 닫힌다.
// 시트에 손대면 멈추고, 한 건의 이미 저장됨·로그인 안 됨·저장 실패는 저절로 닫지 않는다(MOB-003 규칙 8). 문구는 MOB-003 사용자 문구 표(iOS `ShareSheetState`와 같다).

/** 공유로 받은 것 한 건의 지금 상태. */
sealed interface ShareRowState {
    /** 받은 것의 짧은 이름(링크 주소, 글 첫 줄, 파일 이름). */
    val label: String

    data class Saving(override val label: String) : ShareRowState

    /** 망이 없거나 서버에 닿지 못해 대기열에 있다. 연결되면 올린다(MOB-003 규칙 3). */
    data class Waiting(override val label: String) : ShareRowState

    /**
     * 새로 저장했다. [kindWord]는 여러 건을 셀 때 쓰는 종류 낱말(`링크`·`글`·`이미지`·`PDF`·`파일`, [shareKindWord]).
     * [bodyArrived]는 보낸 앱이 본문(글·이미지·파일)을 넘겼는지(링크만이면 false, MOB-003 규칙 4).
     */
    data class Saved(override val label: String, val number: Int, val kindWord: String, val bodyArrived: Boolean) : ShareRowState

    data class Duplicate(override val label: String, val number: Int) : ShareRowState

    data class InTrash(override val label: String, val number: Int) : ShareRowState

    data class NotSignedIn(override val label: String) : ShareRowState

    /** 저장하지 못했다. 문구는 [shareFailureText]. */
    data class Failed(override val label: String, val failure: ShareFailure) : ShareRowState
}

/**
 * 저장 실패 이유(Swift 저장 결과의 `reason`: `tooLarge`·`unsupportedFormat`·`disconnected`·`timedOut`·`serverError`,
 * 받는 쪽 이유 `missingFile`). COM-004 문구에 쓰는 파일 이름·크기·확장자를 함께 든다.
 */
data class ShareFailure(
    val reason: String,
    val fileName: String? = null,
    val bytes: Long? = null,
    val fileExtension: String? = null,
)

/** 줄 앞 기호와 색. [PLAIN]은 기호 없는 흐린 줄이다. */
enum class ShareTone { OK, WARN, ERROR, MUTED, PLAIN }

/** 시트의 한 줄. */
data class ShareLine(val tone: ShareTone, val text: String)

/** 시트 내용: 제목 한 줄, 그 아래 흐린 줄들, 맨 아래 닫힘 안내(없으면 null). */
data class ShareSheetContent(val headline: ShareLine, val body: List<ShareLine>, val footer: String?)

/** 자료 종류 낱말. 파일은 PDF만 따로 부른다(iOS 여러 건 결과와 같다). */
fun shareKindWord(itemKind: String, label: String): String = when (itemKind) {
    "link" -> "링크"
    "text" -> "글"
    "image" -> "이미지"
    else -> if (label.lowercase().endsWith(".pdf")) "PDF" else "파일"
}

/** MOB-003 사용자 문구 표대로 시트 내용을 만든다. 여러 건은 끝난 뒤 결과로 센다(규칙 5). */
fun shareSheetContent(rows: List<ShareRowState>): ShareSheetContent {
    val saving = rows.filterIsInstance<ShareRowState.Saving>()
    if (rows.isEmpty() || saving.isNotEmpty()) {
        return ShareSheetContent(ShareLine(ShareTone.PLAIN, "저장하는 중"), saving.map { ShareLine(ShareTone.PLAIN, it.label) }, null)
    }
    val footer = when {
        shareSheetClosesByItself(rows) -> AUTO_CLOSE_FOOTER
        shareSheetNeedsSignIn(rows) -> STAYS_OPEN_FOOTER
        else -> null
    }
    val single = rows.singleOrNull()
    return when {
        rows.all { it is ShareRowState.NotSignedIn } -> ShareSheetContent(
            ShareLine(ShareTone.ERROR, "저장 안 됨: 로그인 안 됨"),
            listOf(ShareLine(ShareTone.PLAIN, "그렙 앱에서 로그인")),
            footer,
        )
        rows.all { it is ShareRowState.Waiting } -> ShareSheetContent(
            ShareLine(ShareTone.MUTED, "올리기 대기 ${rows.size}건"),
            listOf(ShareLine(ShareTone.PLAIN, "연결되면 올림")),
            footer,
        )
        single != null -> singleContent(single, footer)
        else -> manyContent(rows, footer)
    }
}

private fun singleContent(row: ShareRowState, footer: String?): ShareSheetContent = when (row) {
    is ShareRowState.Saved -> ShareSheetContent(
        ShareLine(ShareTone.OK, "저장됨 → ${row.number}번"),
        // MOB-003 규칙 4: 다른 앱이 링크만 넘겼으면 요약 대신 본문이 없다고 알린다.
        listOf(if (row.bodyArrived) ShareLine(ShareTone.PLAIN, "요약 생성 중") else ShareLine(ShareTone.WARN, "본문 못 가져옴: 공유된 것이 링크뿐")),
        footer,
    )
    is ShareRowState.Duplicate -> ShareSheetContent(ShareLine(ShareTone.WARN, "이미 저장됨 → ${row.number}번"), emptyList(), footer)
    is ShareRowState.InTrash -> ShareSheetContent(
        ShareLine(ShareTone.WARN, "휴지통에 있음 → ${row.number}번. 되살리기 ${row.number}"),
        emptyList(),
        footer,
    )
    is ShareRowState.Failed -> ShareSheetContent(
        ShareLine(ShareTone.ERROR, failedHeadline(row)),
        emptyList(),
        footer,
    )
    // 로그인 안 됨·대기·저장 중은 [shareSheetContent]에서 먼저 처리한다.
    is ShareRowState.NotSignedIn, is ShareRowState.Waiting, is ShareRowState.Saving ->
        ShareSheetContent(ShareLine(ShareTone.PLAIN, row.label), emptyList(), footer)
}

/** 형식·크기 거절은 COM-004·COM-005 문구 그대로다(MOB-003 사용자 문구). 그 문구가 이미 이름을 담아 뒤에 이름을 붙이지 않는다. */
private val REJECTED_REASONS = setOf("tooLarge", "textTooLarge", "unsupportedFormat")

private fun failedHeadline(row: ShareRowState.Failed): String {
    val reason = "저장 안 됨: ${shareFailureText(row.failure)}"
    return if (row.failure.reason in REJECTED_REASONS) reason else "$reason  ${row.label}"
}

/**
 * 여러 건(MOB-003 규칙 5): `✓ 저장됨 N건` / `링크 2 · 이미지 1 · 이미 저장됨 1건 · 실패 1건`.
 * 모두 이미 저장됨이면 `저장됨 0건` 대신 `✓ 이미 저장됨 N건`이다.
 */
private fun manyContent(rows: List<ShareRowState>, footer: String?): ShareSheetContent {
    if (allAlreadySaved(rows)) {
        return ShareSheetContent(ShareLine(ShareTone.OK, "이미 저장됨 ${rows.size}건"), emptyList(), footer)
    }
    val savedKinds = rows.filterIsInstance<ShareRowState.Saved>().map { it.kindWord }
    val kinds = savedKinds.distinct().map { kind -> "$kind ${savedKinds.count { it == kind }}" }
    val counted = listOf(
        "이미 저장됨" to rows.count { it is ShareRowState.Duplicate || it is ShareRowState.InTrash },
        "올리기 대기" to rows.count { it is ShareRowState.Waiting },
        "실패" to rows.count { it is ShareRowState.Failed || it is ShareRowState.NotSignedIn },
    ).filter { it.second > 0 }.map { "${it.first} ${it.second}건" }
    val breakdown = (kinds + counted).joinToString(" · ")
    return ShareSheetContent(
        ShareLine(ShareTone.OK, "저장됨 ${savedKinds.size}건"),
        if (breakdown.isEmpty()) emptyList() else listOf(ShareLine(ShareTone.PLAIN, breakdown)),
        footer,
    )
}

/** COM-004·COM-005·COM-010 실패 문구. `20MB 넘음 (a.pdf · 24MB)`, `2MB 넘음 (글 · 2.2MB)`, `받지 않는 형식 (.zip)`. */
fun shareFailureText(failure: ShareFailure): String = when (failure.reason) {
    "disconnected" -> "연결 끊김"
    "timedOut" -> "응답 없음"
    "tooLarge" -> {
        val detail = listOfNotNull(failure.fileName, failure.bytes?.let(::megabytes)).joinToString(" · ")
        if (detail.isEmpty()) "${UPLOAD_LIMIT_MEGABYTES}MB 넘음" else "${UPLOAD_LIMIT_MEGABYTES}MB 넘음 ($detail)"
    }
    "textTooLarge" -> {
        val detail = listOfNotNull("글", failure.bytes?.let(::megabytes)).joinToString(" · ")
        "${TEXT_LIMIT_MEGABYTES}MB 넘음 ($detail)"
    }
    "unsupportedFormat" -> failure.fileExtension?.takeIf { it.isNotEmpty() }?.let { "받지 않는 형식 (.$it)" } ?: "받지 않는 형식"
    "missingFile" -> "파일을 읽지 못함"
    else -> "서버 오류"
}

/** `24MB`·`21.5MB`(터미널 `TerminalFormat.formatMegabytes`와 같은 규칙). */
private fun megabytes(bytes: Long): String {
    val rounded = kotlin.math.round(bytes / (1024.0 * 1024.0) * 10.0) / 10.0
    return if (rounded % 1.0 == 0.0) "${rounded.toLong()}MB" else "${rounded}MB"
}

/** COM-004 규칙 8 업로드 상한. */
private const val UPLOAD_LIMIT_MEGABYTES = 20

/** COM-005 값: 글 본문 크기 상한(core `ContentLimits.textMegabytes`와 같은 값). */
private const val TEXT_LIMIT_MEGABYTES = 2

private const val AUTO_CLOSE_FOOTER = "→ 2초 뒤 닫힘 · 시트에 손대면 멈춤"
private const val STAYS_OPEN_FOOTER = "→ 닫기를 누를 때까지 열림"

/** 여러 건이 모두 이미 저장돼 있었는지. 휴지통에 있는 것도 이미 저장된 것으로 센다. */
private fun allAlreadySaved(rows: List<ShareRowState>): Boolean =
    rows.size > 1 && rows.all { it is ShareRowState.Duplicate || it is ShareRowState.InTrash }

/** 모든 줄이 끝났고(저장됨·대기열) 사용자가 볼 것이 없으면 저절로 닫는다. 여러 건이 모두 이미 저장됨이어도 닫는다(MOB-003 규칙 8). */
fun shareSheetClosesByItself(rows: List<ShareRowState>): Boolean =
    rows.isNotEmpty() && (rows.all { it is ShareRowState.Saved || it is ShareRowState.Waiting } || allAlreadySaved(rows))

/** 앱 로그인으로 안내할지. */
fun shareSheetNeedsSignIn(rows: List<ShareRowState>): Boolean = rows.any { it is ShareRowState.NotSignedIn }

/**
 * 반투명 바탕 위 아래쪽 시트(시안 M4). 두더지와 `그렙에 저장` 머리, 결과 상자, 저절로 닫힐 때까지 남은 시간 막대, 초록 `닫기`.
 * 바탕을 누르면 닫는다. 시트 안을 누르면 [onInteract](저절로 닫기 멈춤). [autoCloseMillis]가 있으면 막대를 그 시간 동안 줄인다.
 */
@Composable
fun ShareSheet(
    rows: List<ShareRowState>,
    onClose: () -> Unit,
    onOpenApp: () -> Unit,
    onInteract: () -> Unit,
    modifier: Modifier = Modifier,
    touched: Boolean = false,
    autoCloseMillis: Long = 2_000L,
) {
    val content = shareSheetContent(rows)
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(Scrim)
            .clickable(interactionSource = null, indication = null, onClick = onClose),
        contentAlignment = Alignment.BottomCenter,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(Surface, RoundedCornerShape(topStart = 16.dp, topEnd = 16.dp))
                .clickable(interactionSource = null, indication = null, onClick = onInteract)
                .navigationBarsPadding()
                .padding(start = 20.dp, end = 20.dp, top = 20.dp, bottom = 16.dp)
                .testTag("shareSheet"),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            SheetHeader()
            ResultBox(content)
            val counting = shareSheetClosesByItself(rows) && !touched
            if (counting) CountdownBar(key = rows, millis = autoCloseMillis)
            content.footer?.takeIf { !touched || it != AUTO_CLOSE_FOOTER }?.let {
                Text(it, color = InkMuted, fontFamily = FontFamily.Monospace, fontSize = 12.sp)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (shareSheetNeedsSignIn(rows)) {
                    SheetButton("앱 열기", filled = false, modifier = Modifier.weight(1f), onClick = onOpenApp)
                }
                SheetButton("닫기", filled = true, modifier = Modifier.weight(1f), onClick = onClose)
            }
        }
    }
}

/** 두더지 + `그렙에 저장`(그렙만 초록) + `공유 시트에서 · 묻는 것 없음`. */
@Composable
private fun SheetHeader() {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        ShareMole(modifier = Modifier.size(48.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = buildAnnotatedString {
                    withStyle(SpanStyle(color = Prompt)) { append("그렙") }
                    withStyle(SpanStyle(color = Ink)) { append("에 저장") }
                },
                fontFamily = FontFamily.Monospace,
                fontSize = 18.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.semantics { heading() },
            )
            Text("공유 시트에서 · 묻는 것 없음", color = InkMuted, fontFamily = FontFamily.Monospace, fontSize = 13.sp)
        }
    }
}

/** 결과 줄을 담는 테두리 상자. 바뀌면 TalkBack이 읽는다. */
@Composable
private fun ResultBox(content: ShareSheetContent) {
    val shape = RoundedCornerShape(12.dp)
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(SurfaceRaised, shape)
            .border(1.dp, Line, shape)
            .padding(14.dp)
            .semantics { liveRegion = LiveRegionMode.Polite }
            .testTag("shareResultBox"),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        ShareLineText(content.headline, headline = true)
        content.body.forEach { ShareLineText(it, headline = false) }
    }
}

@Composable
private fun ShareLineText(line: ShareLine, headline: Boolean) {
    val (symbol, color) = when (line.tone) {
        ShareTone.OK -> "✓" to Prompt
        ShareTone.WARN -> "!" to Notice
        ShareTone.ERROR -> "✗" to Danger
        ShareTone.MUTED -> "·" to InkMuted
        ShareTone.PLAIN -> null to InkMuted
    }
    Text(
        text = buildAnnotatedString {
            if (symbol != null) withStyle(SpanStyle(color = color, fontWeight = FontWeight.Bold)) { append("$symbol ") }
            withStyle(SpanStyle(color = if (headline) Ink else InkMuted)) { append(line.text) }
        },
        fontFamily = FontFamily.Monospace,
        fontSize = if (headline) 15.sp else 13.sp,
        fontWeight = if (headline) FontWeight.Bold else FontWeight.Normal,
    )
}

/** 저절로 닫힐 때까지 남은 시간. 시트에 손대면 사라진다(iOS #325와 같다). */
@Composable
private fun CountdownBar(key: Any, millis: Long) {
    val progress = remember(key) { Animatable(1f) }
    LaunchedEffect(key) {
        progress.animateTo(0f, tween(durationMillis = millis.toInt(), easing = LinearEasing))
    }
    Canvas(modifier = Modifier.fillMaxWidth().height(4.dp).clearAndSetSemantics {}) {
        drawRect(Line)
        drawRect(Prompt, size = Size(size.width * progress.value, size.height))
    }
}

@Composable
private fun SheetButton(label: String, filled: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    Box(
        modifier = modifier
            .heightIn(min = 52.dp)
            .background(if (filled) Prompt else SurfaceRaised, shape)
            .border(1.dp, if (filled) Prompt else Line, shape)
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label,
            color = if (filled) Color.Black else Prompt,
            fontFamily = FontFamily.Monospace,
            fontSize = 16.sp,
            fontWeight = FontWeight.Bold,
        )
    }
}

/** 종이를 든 두더지(시안 M4 `mascot: save`, iOS `ShareMoleView`·터미널 두더지 `hold`와 같은 그림). 꾸밈이라 읽지 않는다. */
@Composable
private fun ShareMole(modifier: Modifier = Modifier) {
    Canvas(modifier = modifier.clearAndSetSemantics {}) {
        val cell = size.width / MOLE_ROWS.size
        MOLE_ROWS.forEachIndexed { y, row ->
            row.forEachIndexed { x, ch ->
                val color = MolePalette[ch] ?: return@forEachIndexed
                drawRect(color, topLeft = Offset(x * cell, y * cell), size = Size(cell + 0.5f, cell + 0.5f))
            }
        }
    }
}

private val MOLE_ROWS = listOf(
    "................", "................", ".....oooooo.....", "....ommmmmmo....",
    "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..",
    "..ohhmowwomhho..", ".ohhhmoqqomhhho.", ".ommmmowwommmmo.", "..ommmoooommmo..",
    "..ommmmmmmmmmo..", ".rrooooooooooor.", "rrrRrrrrrrRrrrrr", ".rrrrrRrrrrrrrr.",
)

private val MolePalette = mapOf(
    'M' to Color(0xFF4A4460), 'R' to Color(0xFF6A4228), 'h' to Color(0xFFF5C9A3),
    'm' to Color(0xFF6C6585), 'o' to Color(0xFF16120F), 'q' to Color(0xFF99A2AD),
    'r' to Color(0xFF8A5A3A), 's' to Color(0xFFF2A0A8), 'w' to Color(0xFFFBFBF8),
)

private val Scrim = Color(0x99000000)
private val Surface = Color(0xFF14171C)
private val SurfaceRaised = Color(0xFF1C2027)
private val Line = Color(0xFF2E343D)
private val Ink = Color(0xFFE7E9EC)
private val InkMuted = Color(0xFF99A2AD)
private val Prompt = Color(0xFF7FE0A3)
private val Notice = Color(0xFFF2C86B)
private val Danger = Color(0xFFFF8F86)
