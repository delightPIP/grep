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

// 공유 받기 결과 시트(#227, 시안 M4, ADR-AND-001). 묻지 않고 저장하고, 끝나면 2초 뒤 닫힌다.
// 시트에 손대면 멈추고, 이미 저장된 자료·로그인 안 됨·저장 실패는 저절로 닫지 않는다(사용자가 봐야 한다).

/** 공유로 받은 것 한 건의 지금 상태. */
sealed interface ShareRowState {
    /** 받은 것의 짧은 이름(링크 주소, 글 첫 줄, 파일 이름). */
    val label: String

    data class Saving(override val label: String) : ShareRowState

    /** 망이 없어 대기열에 있다. 연결되면 올린다. */
    data class Waiting(override val label: String) : ShareRowState

    /** 새로 저장했다. `bodyArrived`는 보낸 앱이 본문(글·이미지·파일)을 넘겼는지(링크만이면 false). */
    data class Saved(override val label: String, val title: String, val bodyArrived: Boolean) : ShareRowState

    data class Duplicate(override val label: String, val number: Int) : ShareRowState

    data class InTrash(override val label: String, val number: Int) : ShareRowState

    data class NotSignedIn(override val label: String) : ShareRowState

    /** `reason`은 Swift 저장 결과의 이유(`tooLarge`·`unsupportedFormat`·`disconnected` 등). */
    data class Failed(override val label: String, val reason: String) : ShareRowState
}

enum class ShareTone { OK, WARN, ERROR, MUTED }

/** 시트의 한 줄. */
data class ShareLine(val tone: ShareTone, val text: String)

/** 줄 문구. 터미널의 같은 상황 문구(COM-001·COM-004·COM-010)를 그대로 쓴다. */
fun shareLines(row: ShareRowState): List<ShareLine> = when (row) {
    is ShareRowState.Saving -> listOf(ShareLine(ShareTone.MUTED, "저장 중  ${row.label}"))
    is ShareRowState.Waiting -> listOf(ShareLine(ShareTone.MUTED, "연결되면 저장  ${row.label}"))
    is ShareRowState.Saved -> listOf(
        ShareLine(ShareTone.OK, "저장됨  ${row.title}"),
        ShareLine(ShareTone.MUTED, if (row.bodyArrived) "본문 옴 · 요약 생성 중" else "링크만 받음 · 본문은 서버가 가져옴"),
    )
    is ShareRowState.Duplicate -> listOf(ShareLine(ShareTone.WARN, "이미 저장됨 → ${row.number}번 (새로 만들지 않음)"))
    is ShareRowState.InTrash -> listOf(ShareLine(ShareTone.WARN, "휴지통에 있음 → ${row.number}번. 되살리기 ${row.number}"))
    is ShareRowState.NotSignedIn -> listOf(ShareLine(ShareTone.ERROR, "로그인 안 됨 → 그렙 앱에서 로그인"))
    is ShareRowState.Failed -> listOf(ShareLine(ShareTone.ERROR, "저장 안 됨: ${failureText(row.reason)}  ${row.label}"))
}

private fun failureText(reason: String): String = when (reason) {
    "disconnected" -> "연결 끊김"
    "timedOut" -> "응답 없음"
    "tooLarge" -> "20MB 넘음"
    "unsupportedFormat" -> "받지 않는 형식"
    "missingFile" -> "파일을 읽지 못함"
    else -> "서버 오류"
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
