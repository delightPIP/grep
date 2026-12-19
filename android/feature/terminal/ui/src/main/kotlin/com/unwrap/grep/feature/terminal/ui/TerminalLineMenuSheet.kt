package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// 줄 메뉴 시트(#226, 모바일 시안 M3·M9, MOB-002, ARC-003·008·011).
// 메뉴의 동작은 모두 터미널 명령으로 보낸다. 기록에는 실제로 실행한 명령이 그대로 남는다(MOB-002 규칙 3).
// 확인은 core 확인 대기를 쓰고, 시트는 서버를 부르지 않는다.

/** 메뉴 한 칸. `afterPick`이면 먼저 `고르기 <번호>`를 보내고, 선택에 들어온 것을 본 뒤 `command`를 보낸다. */
internal data class LineMenuAction(
    val label: String,
    val command: String?,
    val afterPick: Boolean = false,
    val asksBundleName: Boolean = false,
)

/**
 * 자료 한 줄의 메뉴(시안 M3: 열기, 고르기, 이것만 넘기기, 묶음, 버리기).
 * `이것만 넘기기`는 다른 자료가 이미 골라져 있으면 그 선택을 지우지 않으려고 뺀다(core에 한 건만 넘기는 명령이 없다).
 */
internal fun lineMenuActions(item: TerminalItemRowUi, selection: Set<Int>): List<LineMenuAction> = buildList {
    add(LineMenuAction("열기", "열기 ${item.number}"))
    add(LineMenuAction(if (item.isPicked) "고르기 빼기" else "고르기", pickCommand(item.number, item.isPicked)))
    if ((selection - item.number).isEmpty()) {
        add(LineMenuAction("이것만 넘기기", "넘기기", afterPick = !item.isPicked))
    }
    add(LineMenuAction("묶음", null, afterPick = !item.isPicked, asksBundleName = true))
    add(LineMenuAction("버리기", "버리기 ${item.number}"))
}

/**
 * `고르기 <번호>` 뒤에 이어 보낼 명령. `고르기`는 서버에 번호를 확인한 뒤 선택에 더하므로,
 * 선택에 들어온 것을 본 뒤에 다음 명령을 보낸다. 고르기가 실패해 그 블록이 끝났는데 선택에 없으면 버린다.
 * 고르기 결과 전에 사용자가 다른 명령을 쳤으면 그 뒤에 불쑥 보내지 않고 버린다.
 * [seenBlockIds]는 메뉴에서 고를 때 이미 있던 블록이다. 예전 `고르기 <번호>` 블록과 헷갈리지 않으려고 뺀다.
 */
internal data class PickFollowUp(val number: Int, val command: String, val seenBlockIds: Set<String> = emptySet()) {
    /** 지금 상태에서 보낼 명령이면 그 명령, 더 기다리면 [WAIT], 버릴 때는 null. */
    fun next(state: TerminalUiState): String? {
        val fresh = state.blocks.filter { it.id !in seenBlockIds }
        val pickAt = fresh.indexOfFirst { it.prompt == "고르기 $number" }
        val typedAfterPick = pickAt >= 0 && fresh.drop(pickAt + 1).any { it.prompt != null }
        if (typedAfterPick) return null
        if (state.selection.any { it.number == number }) return command
        if (pickAt < 0) return WAIT
        return if (fresh[pickAt].entries.isNotEmpty()) null else WAIT
    }

    companion object {
        const val WAIT = ""
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun TerminalLineMenuSheet(
    item: TerminalItemRowUi,
    selection: Set<Int>,
    onDismiss: () -> Unit,
    onAction: (LineMenuAction) -> Unit,
) {
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = SurfaceRaisedColor,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .testTag("terminalLineMenu"),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            SheetTitle("${item.number}  ${item.title}")
            lineMenuActions(item, selection).forEach { action ->
                SheetRow(label = action.label, danger = action.label == "버리기", onClick = { onAction(action) })
            }
        }
    }
}

/** 시안 M9: 묶음 이름을 받는다. 이름 규칙은 core가 본다(`bundleNameInvalid`). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun TerminalBundleNameSheet(onDismiss: () -> Unit, onSubmit: (String) -> Unit) {
    var name by remember { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
    val submit = { if (name.isNotBlank()) onSubmit(name.trim()) }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = SurfaceRaisedColor,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .testTag("terminalBundleNameSheet"),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            SheetTitle("묶음 이름")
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
                    value = name,
                    onValueChange = { name = it },
                    singleLine = true,
                    textStyle = TextStyle(color = InkColor, fontFamily = FontFamily.Monospace, fontSize = 14.sp),
                    cursorBrush = SolidColor(PromptColor),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions(onDone = { submit() }),
                    modifier = Modifier
                        .fillMaxWidth()
                        .focusRequester(focus)
                        .semantics { contentDescription = "묶음 이름" },
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                SheetButton("묶음", primary = true, modifier = Modifier.weight(1f), onClick = submit)
                SheetButton("취소", modifier = Modifier.weight(1f), onClick = onDismiss)
            }
        }
    }
}

/**
 * 확인 질문 시트(시안 M9, MOB-002 규칙 4). 낱말 버튼은 실행 낱말을 친 것과 같고, `취소`는 다른 입력과 같다(`· 취소됨`).
 * 시트를 끌어 닫거나 바깥을 눌러도 `취소`를 보낸다. core가 확인을 계속 기다리지 않게 한다(AOS-9).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun TerminalConfirmSheet(confirm: TerminalConfirmUi, onSubmit: (String) -> Unit) {
    // 버튼으로 답해도 시트가 닫히며 onDismissRequest가 다시 불린다. 한 질문에 한 번만 보낸다(에뮬레이터 확인 #221).
    var answered by remember(confirm) { mutableStateOf(false) }
    val answer: (String) -> Unit = { word ->
        if (!answered) {
            answered = true
            onSubmit(word)
        }
    }
    ModalBottomSheet(
        onDismissRequest = { answer(CANCEL_INPUT) },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = SurfaceRaisedColor,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .testTag("terminalConfirmSheet"),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            SheetTitle(confirm.question)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                SheetButton(confirm.word, danger = true, modifier = Modifier.weight(1f), onClick = { answer(confirm.word) })
                SheetButton(CANCEL_WORD, modifier = Modifier.weight(1f), onClick = { answer(CANCEL_INPUT) })
            }
        }
    }
}

private const val CANCEL_WORD = "취소"

/**
 * `취소`와 시트 밖 누르기는 빈 입력과 같다(iOS `TerminalConfirmSheet`, COM-007 규칙 5·6).
 * core는 확인 대기 중의 다른 입력을 `· 취소됨` 뒤 명령으로 다시 실행하므로, 낱말 `취소`를 보내면 `없는 명령: 취소`가 붙는다.
 */
private const val CANCEL_INPUT = ""

@Composable
private fun SheetTitle(text: String) {
    Text(
        text = text,
        color = InkColor,
        fontFamily = FontFamily.Monospace,
        fontSize = 15.sp,
        fontWeight = FontWeight.Bold,
        maxLines = 2,
        modifier = Modifier.padding(bottom = 4.dp),
    )
}

@Composable
private fun SheetRow(label: String, danger: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 4.dp),
        contentAlignment = Alignment.CenterStart,
    ) {
        Text(
            text = label,
            color = if (danger) DangerColor else CommandColor,
            fontFamily = FontFamily.Monospace,
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
        )
    }
}

@Composable
private fun SheetButton(
    label: String,
    modifier: Modifier = Modifier,
    primary: Boolean = false,
    danger: Boolean = false,
    onClick: () -> Unit,
) {
    val color = when {
        danger -> DangerColor
        primary -> PromptColor
        else -> InkColor
    }
    Box(
        modifier = modifier
            .heightIn(min = 44.dp)
            .background(SurfaceColor, RoundedCornerShape(4.dp))
            .border(1.dp, if (danger) DangerColor else LineColor, RoundedCornerShape(4.dp))
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(text = label, color = color, fontFamily = FontFamily.Monospace, fontSize = 14.sp, fontWeight = FontWeight.Bold)
    }
}
