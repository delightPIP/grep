package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * `고치기` 편집 칸(commands 3절 고치기, 화면 W24, 웹 `ReviseForm`). 모달 없이 출력 안에 제목·`요약 (직접 고침)` 두 칸을 열고
 * 첫 칸에 초점을 둔다. 키보드 다음은 다음 칸, 마지막 칸의 완료는 저장. 웹의 Enter·Esc 대신 `저장`·`취소` 칩을 둔다.
 * 고친 값은 저장 전까지 이 칸만 들고 있다.
 */
@Composable
internal fun TerminalReviseForm(
    revising: TerminalReviseUi,
    onSubmit: (number: Int, title: String, summary: String) -> Unit,
    onCancel: () -> Unit,
) {
    var title by rememberSaveable(revising.number) { mutableStateOf(revising.title) }
    var summary by rememberSaveable(revising.number) { mutableStateOf(revising.summary) }
    val titleFocus = remember { FocusRequester() }
    LaunchedEffect(revising.number) { runCatching { titleFocus.requestFocus() } }
    val save = { onSubmit(revising.number, title, summary) }

    Column(
        modifier = Modifier.testTag("terminalReviseForm"),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        TerminalTextLine(TerminalEntryUi.TextLine(TerminalTone.INFO, "·", "고치기 ${revising.number}  ${revising.title}"))
        ReviseField(
            label = "제목",
            value = title,
            onValueChange = { title = it },
            imeAction = ImeAction.Next,
            modifier = Modifier.focusRequester(titleFocus),
        )
        ReviseField(
            label = "요약 (직접 고침)",
            value = summary,
            onValueChange = { summary = it },
            imeAction = ImeAction.Done,
            onImeAction = save,
        )
        TerminalChipLine(
            line = TerminalEntryUi.ChipLine(
                prefix = "→ ",
                chips = listOf(TerminalChipUi("저장", "저장"), TerminalChipUi("취소", "취소")),
                separator = " · ",
            ),
            onChip = { chip -> if (chip.command == "저장") save() else onCancel() },
        )
    }
}

@Composable
private fun ReviseField(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    imeAction: ImeAction,
    modifier: Modifier = Modifier,
    onImeAction: () -> Unit = {},
) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(text = label, color = InkMutedColor, fontFamily = FontFamily.Monospace, fontSize = 12.sp)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 44.dp)
                .background(SurfaceColor, RoundedCornerShape(4.dp))
                .border(1.dp, LineColor, RoundedCornerShape(4.dp))
                .padding(horizontal = 10.dp, vertical = 10.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            BasicTextField(
                value = value,
                onValueChange = onValueChange,
                textStyle = TextStyle(color = InkColor, fontFamily = FontFamily.Monospace, fontSize = 14.sp),
                cursorBrush = SolidColor(PromptColor),
                keyboardOptions = KeyboardOptions(imeAction = imeAction),
                singleLine = true,
                // 다음은 기본 동작(다음 칸으로)을 두고, 완료만 저장으로 잇는다.
                keyboardActions = if (imeAction == ImeAction.Done) KeyboardActions(onDone = { onImeAction() }) else KeyboardActions.Default,
                modifier = modifier
                    .fillMaxWidth()
                    .semantics { contentDescription = label },
            )
        }
    }
}
