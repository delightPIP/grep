package com.unwrap.grep.feature.share.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// 공유 받기 결과 시트(#227, 시안 M4, ADR-AND-001, MOB-003). 묻지 않고 저장하고, 저장되거나 대기열에 넣으면 2초 뒤 닫힌다.
// 시트에 손대면 멈추고, 이미 저장됨·로그인 안 됨·저장 실패는 저절로 닫지 않는다(MOB-003 규칙 8).

/** 공유로 받은 것 한 건의 지금 상태. */
sealed interface ShareRowState {
    /** 받은 것의 짧은 이름(링크 주소, 글 첫 줄, 파일 이름). */
    val label: String

    data class Saving(override val label: String) : ShareRowState

    /** 망이 없거나 서버에 닿지 못해 대기열에 있다. 연결되면 올린다(MOB-003 규칙 3). */
    data class Waiting(override val label: String) : ShareRowState

    /** 새로 저장했다. `bodyArrived`는 보낸 앱이 본문(글·이미지·파일)을 넘겼는지(링크만이면 false). */
    data class Saved(override val label: String, val title: String, val bodyArrived: Boolean) : ShareRowState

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

enum class ShareTone { OK, WARN, ERROR, MUTED }

/** 시트의 한 줄. */
data class ShareLine(val tone: ShareTone, val text: String)

/** 줄 문구. 정책 문구(MOB-003)와 터미널의 같은 상황 문구(COM-001·COM-004·COM-010)를 쓴다. */
fun shareLines(row: ShareRowState): List<ShareLine> = when (row) {
    is ShareRowState.Saving -> listOf(ShareLine(ShareTone.MUTED, "저장 중  ${row.label}"))
    is ShareRowState.Waiting -> listOf(ShareLine(ShareTone.MUTED, "올리기 대기  ${row.label}"))
    is ShareRowState.Saved -> buildList {
        add(ShareLine(ShareTone.OK, "저장됨  ${row.title}"))
        // MOB-003 규칙 4: 다른 앱이 링크만 넘겼으면 링크를 저장하고 본문이 없다고 알린다.
        if (!row.bodyArrived) add(ShareLine(ShareTone.WARN, "본문 못 가져옴: 공유된 것이 링크뿐"))
    }
    is ShareRowState.Duplicate -> listOf(ShareLine(ShareTone.WARN, "이미 저장됨 → ${row.number}번 (새로 만들지 않음)"))
    is ShareRowState.InTrash -> listOf(ShareLine(ShareTone.WARN, "휴지통에 있음 → ${row.number}번. 되살리기 ${row.number}"))
    is ShareRowState.NotSignedIn -> listOf(ShareLine(ShareTone.ERROR, "저장 안 됨: 로그인 안 됨 → 그렙 앱에서 로그인"))
    is ShareRowState.Failed -> listOf(ShareLine(ShareTone.ERROR, "저장 안 됨: ${shareFailureText(row.failure)}  ${row.label}"))
}

/** COM-004·COM-010 실패 문구. `20MB 넘음 (a.pdf · 24MB)`, `받지 않는 형식 (.zip)`. */
fun shareFailureText(failure: ShareFailure): String = when (failure.reason) {
    "disconnected" -> "연결 끊김"
    "timedOut" -> "응답 없음"
    "tooLarge" -> {
        val detail = listOfNotNull(failure.fileName, failure.bytes?.let(::megabytes)).joinToString(" · ")
        if (detail.isEmpty()) "${UPLOAD_LIMIT_MEGABYTES}MB 넘음" else "${UPLOAD_LIMIT_MEGABYTES}MB 넘음 ($detail)"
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

/**
 * 여러 건이면 끝난 뒤 결과를 센다(MOB-003 규칙 5). 이미 저장된 것은 저장됨 건수에 넣지 않고 따로 센다.
 * 한 건이거나 아직 저장 중인 것이 있으면 null.
 */
fun shareResultCount(rows: List<ShareRowState>): String? {
    if (rows.size < 2 || rows.any { it is ShareRowState.Saving }) return null
    val parts = listOf(
        "저장" to rows.count { it is ShareRowState.Saved },
        "이미 저장됨" to rows.count { it is ShareRowState.Duplicate || it is ShareRowState.InTrash },
        "올리기 대기" to rows.count { it is ShareRowState.Waiting },
        "저장 안 됨" to rows.count { it is ShareRowState.Failed || it is ShareRowState.NotSignedIn },
    )
    return parts.filter { it.second > 0 }.joinToString(" · ") { "${it.first} ${it.second}건" }
}

/** 모든 줄이 끝났고(저장됨·대기열) 사용자가 볼 것이 없으면 저절로 닫는다. */
fun shareSheetClosesByItself(rows: List<ShareRowState>): Boolean =
    rows.isNotEmpty() && rows.all { it is ShareRowState.Saved || it is ShareRowState.Waiting }

/** 앱 로그인으로 안내할지. */
fun shareSheetNeedsSignIn(rows: List<ShareRowState>): Boolean = rows.any { it is ShareRowState.NotSignedIn }

/** 시트 머리. 여러 건이면 건수를 붙인다. */
fun shareSheetTitle(rows: List<ShareRowState>): String = if (rows.size > 1) "그렙에 저장 · ${rows.size}건" else "그렙에 저장"

/**
 * 반투명 바탕 위 아래쪽 시트. 바탕을 누르면 닫는다. 시트 안을 누르면 [onInteract](저절로 닫기 멈춤).
 */
@Composable
fun ShareSheet(
    rows: List<ShareRowState>,
    onClose: () -> Unit,
    onOpenApp: () -> Unit,
    onInteract: () -> Unit,
    modifier: Modifier = Modifier,
) {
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
                .background(Surface, RoundedCornerShape(topStart = 12.dp, topEnd = 12.dp))
                .clickable(interactionSource = null, indication = null, onClick = onInteract)
                .navigationBarsPadding()
                .padding(16.dp)
                .semantics { liveRegion = LiveRegionMode.Polite }
                .testTag("shareSheet"),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Text(shareSheetTitle(rows), color = Ink, fontFamily = FontFamily.Monospace, fontSize = 15.sp, fontWeight = FontWeight.Bold)
            rows.forEach { row -> shareLines(row).forEach { ShareLineText(it) } }
            shareResultCount(rows)?.let { ShareLineText(ShareLine(ShareTone.MUTED, it)) }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 6.dp)) {
                if (shareSheetNeedsSignIn(rows)) {
                    SheetButton("앱 열기", Prompt, Modifier.weight(1f), onOpenApp)
                }
                SheetButton("닫기", Ink, Modifier.weight(1f), onClose)
            }
        }
    }
}

@Composable
private fun ShareLineText(line: ShareLine) {
    val (symbol, color) = when (line.tone) {
        ShareTone.OK -> "✓" to Prompt
        ShareTone.WARN -> "!" to Notice
        ShareTone.ERROR -> "✗" to Danger
        ShareTone.MUTED -> "·" to InkMuted
    }
    Row(verticalAlignment = Alignment.Top) {
        Text(symbol, color = color, fontFamily = FontFamily.Monospace, fontSize = 14.sp, fontWeight = FontWeight.Bold, modifier = Modifier.width(20.dp))
        Text(line.text, color = if (line.tone == ShareTone.MUTED) InkMuted else Ink, fontFamily = FontFamily.Monospace, fontSize = 13.sp)
    }
}

@Composable
private fun SheetButton(label: String, color: Color, modifier: Modifier, onClick: () -> Unit) {
    Box(
        modifier = modifier
            .heightIn(min = 44.dp)
            .background(SurfaceRaised, RoundedCornerShape(4.dp))
            .border(1.dp, Line, RoundedCornerShape(4.dp))
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, color = color, fontFamily = FontFamily.Monospace, fontSize = 14.sp, fontWeight = FontWeight.Bold)
    }
}

private val Scrim = Color(0x99000000)
private val Surface = Color(0xFF14171C)
private val SurfaceRaised = Color(0xFF1C2027)
private val Line = Color(0xFF2E343D)
private val Ink = Color(0xFFE7E9EC)
private val InkMuted = Color(0xFF99A2AD)
private val Prompt = Color(0xFF7FE0A3)
private val Notice = Color(0xFFF2C86B)
private val Danger = Color(0xFFFF8F86)
