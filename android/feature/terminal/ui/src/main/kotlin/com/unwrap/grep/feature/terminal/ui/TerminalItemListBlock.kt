package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun ItemListBlock(
    entry: TerminalEntryUi.ItemList,
    onPick: (Int) -> Unit,
    onMoreRequested: () -> Unit,
    onMenu: (TerminalItemRowUi) -> Unit = {},
    onRevise: (Int) -> Unit = {},
) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        if (entry.header != null) {
            Text(
                text = entry.header,
                color = InkMutedColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
            )
        }
        entry.items.forEach { item ->
            MobileItemRow(
                item = item,
                onClick = { onPick(item.number) },
                onMenu = { onMenu(item) },
                onRevise = { onRevise(item.number) },
            )
        }
        if (entry.hasMore) {
            Text(
                text = "→ 더 보기",
                color = CommandColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 14.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .heightIn(min = 44.dp)
                    .clickable(role = Role.Button, onClick = onMoreRequested)
                    .wrapContentHeight(),
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalFoundationApi::class)
@Composable
internal fun MobileItemRow(
    item: TerminalItemRowUi,
    onClick: () -> Unit,
    onMenu: (() -> Unit)? = null,
    onRevise: (() -> Unit)? = null,
) {
    val backgroundColor = if (item.isPicked) SelectColor else Color.Transparent
    val numberPrefix = if (item.isPicked) "▸${item.number}" else "${item.number}"
    val numberColor = if (item.isPicked) CommandColor else InkMutedColor

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(backgroundColor, RoundedCornerShape(6.dp))
            // 시안 M3: 누르면 고르고, 길게 누르면 메뉴 시트. 고른 상태는 색과 `▸`뿐 아니라 TalkBack에도 `선택됨`으로 알린다.
            .combinedClickable(
                role = Role.Button,
                onClickLabel = if (item.isPicked) "고르기 빼기" else "고르기",
                onClick = onClick,
                onLongClick = onMenu,
                onLongClickLabel = "메뉴",
            )
            .semantics { selected = item.isPicked }
            .padding(horizontal = 8.dp, vertical = 8.dp)
            .testTag("itemRow_${item.number}"),
        verticalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(
                text = numberPrefix,
                color = numberColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
            )
            Text(
                text = item.title,
                color = InkColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 14.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            if (onMenu != null) {
                // 시안 M3 오른쪽 `⋯`. 터치 목표 44dp.
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clickable(role = Role.Button, onClick = onMenu)
                        .clearAndSetSemantics { contentDescription = "${item.number}번 메뉴"; role = Role.Button }
                        .testTag("itemMenu_${item.number}"),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(text = "⋯", color = InkMutedColor, fontFamily = FontFamily.Monospace, fontSize = 16.sp)
                }
            }
        }
        if (item.meta.isNotEmpty()) {
            Text(
                text = item.meta,
                color = InkMutedColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 12.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(start = 28.dp),
            )
        }
        if (!item.summary.isNullOrEmpty()) {
            val blockedPrefix = "! 본문 못 가져옴 → "
            if (item.summaryIsWarning && item.summary.startsWith(blockedPrefix) && onRevise != null) {
                // U14-B-07·MOB-002 규칙 2: `→ 고치기 N` 꼬리표는 누르면 바로 실행한다.
                Row(
                    modifier = Modifier
                        .padding(start = 28.dp)
                        .clickable(role = Role.Button, onClick = onRevise)
                        .testTag("reviseChip_${item.number}"),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = buildAnnotatedString {
                            withStyle(SpanStyle(color = NoticeColor)) { append(blockedPrefix) }
                            withStyle(SpanStyle(color = CommandColor, fontWeight = FontWeight.Bold)) {
                                append(item.summary.removePrefix(blockedPrefix))
                            }
                        },
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        lineHeight = 19.sp,
                    )
                }
            } else {
                Text(
                    text = item.summary,
                    color = if (item.summaryIsWarning) NoticeColor else InkMutedColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    lineHeight = 19.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(start = 28.dp),
                )
            }
        }
        if (item.matchLabel != null || item.tags.isNotEmpty()) {
            FlowRow(
                modifier = Modifier.padding(start = 28.dp, top = 2.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                if (item.matchLabel != null) {
                    Text(
                        text = item.matchLabel,
                        color = NoticeColor,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.sp,
                        modifier = Modifier
                            .background(SurfaceRaisedColor, RoundedCornerShape(3.dp))
                            .border(1.dp, LineColor, RoundedCornerShape(3.dp))
                            .padding(horizontal = 6.dp, vertical = 2.dp),
                    )
                }
                item.tags.forEach { tag ->
                    Text(
                        text = "#$tag",
                        color = CommandColor,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 12.sp,
                    )
                }
            }
        }
    }
}

@Composable
internal fun CommandHintLine(
    hint: TerminalEntryUi.CommandHint,
    onClick: () -> Unit,
    onAlternative: (TerminalEntryUi.HintAlternative) -> Unit = {},
) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(
            text = buildAnnotatedString {
                withStyle(SpanStyle(color = InkMutedColor)) { append(hint.prefix) }
                withStyle(SpanStyle(color = CommandColor, fontWeight = FontWeight.Bold)) { append(hint.command) }
                if (hint.suffix.isNotEmpty()) {
                    withStyle(SpanStyle(color = InkMutedColor)) { append(hint.suffix) }
                }
            },
            fontFamily = FontFamily.Monospace,
            fontSize = 13.sp,
            modifier = Modifier
                .heightIn(min = 44.dp)
                .clickable(role = Role.Button, onClick = onClick)
                .wrapContentHeight(),
        )
        // 명령 하나가 누르는 곳 하나다. `묶음 <이름>`을 눌러 `넘기기`가 나가지 않게 따로 둔다(MOB-002).
        hint.alternative?.let { alternative ->
            Text(
                text = alternative.joiner,
                color = InkMutedColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
            )
            Text(
                text = alternative.label,
                color = CommandColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .heightIn(min = 44.dp)
                    .clickable(role = Role.Button) { onAlternative(alternative) }
                    .wrapContentHeight(),
            )
        }
    }
}
