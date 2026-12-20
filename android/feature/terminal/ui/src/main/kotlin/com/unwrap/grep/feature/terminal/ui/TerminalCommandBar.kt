package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * 입력줄에 보일 값. 칩·명령 격자·보관함이 글을 채우면 커서를 글 끝에 둔다.
 * 글이 그대로면 사용자가 옮긴 커서를 건드리지 않는다.
 */
internal fun commandInputValue(shown: TextFieldValue, input: String): TextFieldValue =
    if (shown.text == input) shown else TextFieldValue(input, TextRange(input.length))

@Composable
internal fun CommandBar(
    input: String,
    expanded: Boolean,
    focusRequester: FocusRequester,
    onToggleExpanded: () -> Unit,
    onInputChange: (String) -> Unit,
    onSubmit: (String) -> Unit,
    onPrefill: (String) -> Unit,
) {
    // `BasicTextField(value: String)`은 바깥에서 글이 바뀌어도 커서 위치를 그대로 둬서, 빈 칸에 채운 글 앞에 커서가 남는다.
    var shownValue by remember { mutableStateOf(TextFieldValue(input, TextRange(input.length))) }
    val fieldValue = commandInputValue(shownValue, input)
    SideEffect { if (fieldValue != shownValue) shownValue = fieldValue }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(SurfaceRaisedColor),
    ) {
        HorizontalDivider(thickness = 1.dp, color = LineColor)

        if (expanded) {
            ExpandedCommandGrid(
                onClose = onToggleExpanded,
                onSubmit = onSubmit,
                onPrefill = onPrefill,
            )
        } else {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                CompactCommandChip(label = "최근", onClick = { onSubmit("최근") }, modifier = Modifier.weight(1f))
                CompactCommandChip(label = "찾기 _", onClick = { onPrefill("찾기 ") }, modifier = Modifier.weight(1f))
                CompactCommandChip(label = "고르기 _", onClick = { onPrefill("고르기 ") }, modifier = Modifier.weight(1f))
                CompactCommandChip(
                    label = "더보기",
                    onClick = onToggleExpanded,
                    modifier = Modifier
                        .weight(1f)
                        .testTag(TerminalTags.MORE_COMMANDS_BUTTON),
                )
            }
        }

        HorizontalDivider(thickness = 1.dp, color = LineColor)

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(
                text = "그렙 ~ $",
                color = PromptColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
            )
            BasicTextField(
                value = fieldValue,
                onValueChange = { next ->
                    shownValue = next
                    if (next.text != input) onInputChange(next.text)
                },
                singleLine = true,
                textStyle = TextStyle(
                    color = InkColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 14.sp,
                ),
                cursorBrush = SolidColor(PromptColor),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                keyboardActions = KeyboardActions(onSend = { onSubmit(input) }),
                decorationBox = terminalFieldFrame(verticalPadding = 0.dp) {
                    if (input.isEmpty()) {
                        Text(
                            text = INPUT_PLACEHOLDER,
                            color = InkMutedColor,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 14.sp,
                            modifier = Modifier.clearAndSetSemantics {},
                        )
                    }
                },
                modifier = Modifier
                    .weight(1f)
                    .focusRequester(focusRequester)
                    // 칸에 이름이 없으면 TalkBack이 "편집 상자"만 읽는다(iOS는 자리표시 글이 이름).
                    .semantics { contentDescription = INPUT_PLACEHOLDER }
                    .testTag(TerminalTags.INPUT_FIELD),
            )
            OutlinedButton(
                onClick = { onSubmit(input) },
                enabled = input.trim().isNotEmpty(),
                shape = RoundedCornerShape(4.dp),
                border = BorderStroke(1.dp, LineColor),
                contentPadding = PaddingValues(horizontal = 12.dp, vertical = 0.dp),
                colors = ButtonDefaults.outlinedButtonColors(
                    containerColor = SurfaceColor,
                    contentColor = PromptColor,
                    disabledContainerColor = SurfaceColor.copy(alpha = 0.5f),
                    disabledContentColor = InkMutedColor,
                ),
                modifier = Modifier
                    .heightIn(min = 44.dp)
                    .testTag(TerminalTags.SUBMIT_BUTTON),
            ) {
                Text(
                    text = "실행",
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
    }
}

@Composable
private fun CompactCommandChip(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Box(
        modifier = modifier
            .heightIn(min = MIN_TOUCH_TARGET)
            .background(SurfaceColor, RoundedCornerShape(4.dp))
            .border(1.dp, LineColor, RoundedCornerShape(4.dp))
            .clickable(role = Role.Button, onClick = onClick)
            .clearAndSetSemantics { contentDescription = spokenChipLabel(label); role = Role.Button }
            .padding(horizontal = 6.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            color = CommandColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

/**
 * 글 칸의 테두리·안쪽 여백(높이 44dp 이상). `BasicTextField`의 `decorationBox`로 써서
 * 보이는 칸 어디를 눌러도 초점이 가게 한다. 테두리를 바깥 `Box`에 두면 글 한 줄만 눌린다.
 */
internal fun terminalFieldFrame(
    verticalPadding: Dp,
    placeholder: @Composable () -> Unit = {},
): @Composable (@Composable () -> Unit) -> Unit = { innerTextField ->
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 44.dp)
            .background(SurfaceColor, RoundedCornerShape(4.dp))
            .border(1.dp, LineColor, RoundedCornerShape(4.dp))
            .padding(horizontal = 10.dp, vertical = verticalPadding),
        contentAlignment = Alignment.CenterStart,
    ) {
        placeholder()
        innerTextField()
    }
}

/** 입력줄 자리표시 글. TalkBack이 칸 이름으로도 읽는다. */
private const val INPUT_PLACEHOLDER = "명령 입력 또는 링크 붙여 넣기"

/** 터치 목표 최소 높이(MOB-001 값 44px). */
private val MIN_TOUCH_TARGET = 44.dp

/** 격자 칸을 여러 줄 넘게 두지 않도록 높이를 묶고, 넘치면 격자 안에서 스크롤한다. */
private val GRID_MAX_HEIGHT = 300.dp

/** 명령 격자 한 칸. 명령이 빈칸으로 끝나면 입력줄에 넣고 커서를 두고, 아니면 바로 실행한다(MOB-002). */
internal data class CommandGridCell(val label: String, val description: String, val command: String) {
    val submitsImmediately: Boolean get() = !command.endsWith(" ")
}

/**
 * 시안 M2 명령 격자. 차례와 설명은 `도움말` 명령 표(웹 `GUIDE_ROWS`, commands 2절)와 같다.
 * 인자가 있어야 하는 명령은 `_`를 붙이고 입력줄에 넣는다.
 */
internal val CommandGridCells: List<CommandGridCell> = listOf(
    CommandGridCell("담기 _", "자료 저장", "담기 "),
    CommandGridCell("최근", "최근 자료 목록", "최근"),
    CommandGridCell("찾기 _", "검색", "찾기 "),
    CommandGridCell("열기 _", "자료 자세히 보기", "열기 "),
    CommandGridCell("찾아두기 _", "검색어 저장", "찾아두기 "),
    CommandGridCell("고르기 _", "번호로 선택", "고르기 "),
    CommandGridCell("넘기기", "AI 도구용 글 복사", "넘기기"),
    CommandGridCell("묶음 _", "선택에 이름 붙이기", "묶음 "),
    CommandGridCell("고치기 _", "제목·요약 수정", "고치기 "),
    CommandGridCell("버리기 _", "삭제", "버리기 "),
    CommandGridCell("되살리기 _", "휴지통에서 돌리기", "되살리기 "),
    CommandGridCell("휴지통", "휴지통 목록", "휴지통"),
    CommandGridCell("휴지통 비우기", "휴지통 영구 삭제", "휴지통 비우기"),
    CommandGridCell("가져오기", "북마크 파일 가져오기", "가져오기"),
    CommandGridCell("연결", "AI 도구 연결", "연결"),
    CommandGridCell("로그아웃", "로그아웃", "로그아웃"),
    CommandGridCell("도움말", "명령 목록", "도움말"),
    CommandGridCell("설명 _", "명령 설명", "설명 "),
)

@Composable
private fun ExpandedCommandGrid(
    onClose: () -> Unit,
    onSubmit: (String) -> Unit,
    onPrefill: (String) -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(
                text = "명령 전체 · _ 는 이어 치기",
                color = InkMutedColor,
                fontFamily = FontFamily.Monospace,
                fontSize = 12.sp,
            )
            Box(
                modifier = Modifier
                    .heightIn(min = MIN_TOUCH_TARGET)
                    .clickable(role = Role.Button, onClick = onClose)
                    .padding(horizontal = 10.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = "닫기",
                    color = CommandColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
        Column(
            modifier = Modifier
                .heightIn(max = GRID_MAX_HEIGHT)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            CommandGridCells.chunked(GRID_COLUMNS).forEach { rowCells ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    rowCells.forEach { cell ->
                        CommandGridKey(cell, onClick = { if (cell.submitsImmediately) onSubmit(cell.command) else onPrefill(cell.command) })
                    }
                    // 마지막 줄이 덜 차도 칸 너비를 맞춘다.
                    repeat(GRID_COLUMNS - rowCells.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
}

private const val GRID_COLUMNS = 3

@Composable
private fun RowScope.CommandGridKey(cell: CommandGridCell, onClick: () -> Unit) {
    Column(
        modifier = Modifier
            .weight(1f)
            .heightIn(min = 52.dp)
            .background(SurfaceColor, RoundedCornerShape(4.dp))
            .border(1.dp, LineColor, RoundedCornerShape(4.dp))
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 6.dp),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            text = cell.label,
            color = CommandColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        Text(
            text = cell.description,
            color = InkMutedColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 10.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}
