package com.unwrap.grep.feature.terminal.ui

import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun WelcomeBlock(
    shareGuideDismissed: Boolean,
    onDismissShareGuide: () -> Unit,
    onSubmit: (String) -> Unit,
    onPrefill: (String) -> Unit,
    onRequestSamples: () -> Unit = {},
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        TerminalHeadBanner()

        TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "자료 0건"))
        // ARC-010 규칙 2: 누르면 바로 샘플을 저장한다. 두 번 눌러도 한 번만 저장하는 것(규칙 7)은 core·서버가 지킨다.
        TerminalChipLine(
            line = TerminalEntryUi.ChipLine(
                prefix = "→ ",
                chips = listOf(TerminalChipUi(label = "샘플 8건으로 해 보기", command = SAMPLES_CHIP)),
                suffix = " 또는 아래에 링크 붙여 넣기",
            ),
            onChip = { onRequestSamples() },
        )
        TerminalTextLine(
            TerminalEntryUi.TextLine(
                TerminalTone.MUTED,
                "·",
                "저장: 다른 앱에서 공유 → 그렙, 또는 링크·글 붙여 넣기",
            ),
        )

        if (!shareGuideDismissed) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(SurfaceRaisedColor, RoundedCornerShape(8.dp))
                    .border(1.dp, LineColor, RoundedCornerShape(8.dp))
                    .padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = "공유 시트에 그렙 꺼내 두기 (처음 한 번)",
                    color = InkColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    text = "1. 브라우저·메모에서 공유 버튼 누르기\n2. 앱 목록에서 그렙 찾기\n3. 고정해 두면 한 번에 저장",
                    color = InkMutedColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 12.sp,
                    lineHeight = 18.sp,
                )
                OutlinedButton(
                    onClick = onDismissShareGuide,
                    shape = RoundedCornerShape(4.dp),
                    border = BorderStroke(1.dp, LineColor),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = SurfaceColor,
                        contentColor = CommandColor,
                    ),
                    modifier = Modifier.heightIn(min = 44.dp),
                ) {
                    Text(
                        text = "알겠음",
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
        }

        val quickCommands = listOf(
            Triple("최근", "최근 자료 목록", true),
            Triple("찾기 ", "검색어 치기", false),
            Triple("고르기 ", "번호로 선택", false),
            Triple("넘기기", "AI 도구용 글 복사", true),
            Triple("도움말", "명령 목록", true),
        )
        quickCommands.forEach { (cmd, desc, immediate) ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 44.dp)
                    .clickable(role = Role.Button) { if (immediate) onSubmit(cmd) else onPrefill(cmd) },
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = cmd.trim(),
                    color = CommandColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.width(68.dp),
                )
                Text(
                    text = desc,
                    color = InkMutedColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                )
            }
        }

        Text(
            text = "→ 아래 버튼을 누르면 실행. _ 붙은 명령은 뒤를 이어 침. 나머지 명령: 더보기",
            color = InkMutedColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 12.sp,
            lineHeight = 18.sp,
        )
    }
}

@Composable
internal fun GuideBlock(
    entry: TerminalEntryUi.Guide,
    onExampleClick: () -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(
            text = entry.header,
            color = InkMutedColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 12.sp,
            lineHeight = 18.sp,
        )
        entry.rows.forEach { row ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = row.korean,
                    color = CommandColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.width(66.dp),
                )
                Text(
                    text = row.english,
                    color = InkMutedColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 12.sp,
                    modifier = Modifier.width(64.dp),
                )
                Text(
                    text = row.description,
                    color = InkColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    modifier = Modifier.weight(1f),
                )
            }
        }
        Row(
            modifier = Modifier
                .heightIn(min = 44.dp)
                .clickable(role = Role.Button, onClick = onExampleClick),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = buildAnnotatedString {
                    withStyle(SpanStyle(color = InkMutedColor)) { append("→ 예: ") }
                    withStyle(SpanStyle(color = CommandColor, fontWeight = FontWeight.Bold)) {
                        append(entry.exampleCommand)
                    }
                },
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
            )
        }
    }
}

/** 머리의 한 문장. 로그인 화면·웹 `TerminalHead`와 같다(COM-009 규칙 5). */
private const val HEAD_LEAD = "저장해 둔 링크·캡처·PDF를 찾아 AI 도구에 붙여 넣을 글로 복사"

/**
 * 첫 화면과 터미널 머리가 같이 쓰는 두더지 머리(시안 MobileHome, iOS `TerminalHeadBanner`):
 * 두더지 옆 `그렙 ~ $`, 한 문장, 표어. 두더지는 장식이고 글자는 한 덩어리로 읽힌다.
 */
@Composable
internal fun TerminalHeadBanner() {
    Row(
        modifier = Modifier.semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        MoleMascotIdle(size = 44.dp)
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = "그렙 ~ $",
                color = PromptColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 26.sp,
                fontWeight = FontWeight.Bold,
            )
            Text(
                text = HEAD_LEAD,
                color = InkColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
                lineHeight = 19.sp,
            )
            Text(
                text = "담기 → 찾기 → 넘기기",
                color = InkMutedColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
            )
        }
    }
}

/** 샘플 칩은 명령이 아니라 core 동작(`samplesRequested`)을 부른다. 칩 모양을 같이 쓰려고 둔 표식이다. */
private const val SAMPLES_CHIP = "샘플"
