package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private val seoulZone: ZoneId = ZoneId.of("Asia/Seoul")
private val monthDayFormatter: DateTimeFormatter = DateTimeFormatter.ofPattern("MM/dd")

/** 연결 목록 날짜 `11/20`. 한국 날짜다(ACC-002 규칙 7, 웹 `paddedKstMonthDay`). 읽지 못하면 받은 글 그대로. */
internal fun connectionMonthDay(iso: String): String =
    runCatching { Instant.parse(iso).atZone(seoulZone).format(monthDayFormatter) }.getOrDefault(iso)

/** 연결 한 줄의 설명 `연결 11/20  읽음 11/21`. 아직 읽지 않았으면 읽음 칸을 뺀다. */
internal fun connectionSub(connection: SettingsConnectionRow): String {
    val read = connection.lastReadAt?.let { "  읽음 ${connectionMonthDay(it)}" }.orEmpty()
    return "연결 ${connectionMonthDay(connection.connectedAt)}$read"
}

/**
 * AI 도구 연결 구역(ACC-002, 시안 26, 웹 `settings.tsx`). 연결마다 `끊기`(`연결 끊기 <번호>`)를 두고,
 * 맨 아래에 연결 주소(`연결`)를 둔다. 확인은 터미널 확인 대기로 받는다. 끊은 뒤에는 core가 연결을 다시 받는다.
 * 설정을 받은 뒤 연결이 없으면 `· 연결 0개`.
 */
@Composable
internal fun SettingsConnectionsSection(
    connections: List<SettingsConnectionRow>,
    onRun: (String) -> Unit,
    isLoaded: Boolean = true,
) {
    SectionHeader("AI 도구 연결")
    if (isLoaded && connections.isEmpty()) {
        MonoText(text = "· 연결 0개", color = LoggedInPalette.InkMuted, size = 13, modifier = Modifier.padding(vertical = 6.dp))
    }
    connections.forEach { connection ->
        GrepSettingRow(
            label = connection.client,
            sub = connectionSub(connection),
            actionLabel = "끊기",
            actionTestTag = "settingsDisconnect_${connection.number}",
            onAction = { onRun("연결 끊기 ${connection.number}") },
        )
    }
    GrepSettingRow(
        label = "연결 주소",
        sub = "AI 도구의 연결(MCP) 설정에 넣는 주소",
        actionLabel = "보기",
        actionTestTag = "settingsConnectionAddress",
        onAction = { onRun("연결") },
    )
}
