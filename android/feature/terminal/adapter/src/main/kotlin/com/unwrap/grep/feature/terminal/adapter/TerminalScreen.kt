package com.unwrap.grep.feature.terminal.adapter

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import com.unwrap.grep.feature.terminal.ui.TerminalUiState
import com.unwrap.grep.feature.terminal.ui.TerminalView
import com.unwrap.grep.generated.TerminalChannelScreen
import com.unwrap.grep.generated.TerminalViewAction

/** 단독 실행 앱이 고르는 Swift `DemoFeature` 원시값. */
const val TERMINAL_KIND = "terminal"

/** 터미널 밖(보관함·설정 탭)에서 터미널에 명령을 보내는 통로. `TerminalScreen`이 붙어 있는 동안만 보낸다. */
class TerminalCommandSender {
    internal var submit: ((String) -> Unit)? = null
    internal var stageInput: ((String) -> Unit)? = null

    fun send(command: String) {
        submit?.invoke(command)
    }

    /** 실행하지 않고 입력줄에 찍는다. */
    fun stage(command: String) {
        stageInput?.invoke(command)
    }
}

/** 채널 화면의 상태와 액션을 순수 뷰(`:feature:terminal:ui`)에 넘긴다. */
@Composable
fun TerminalScreen(
    screen: TerminalChannelScreen,
    scrollToBottomTrigger: Int = 0,
    onSelectionCountChanged: (Int) -> Unit = {},
    onContextChanged: (itemCount: Int?, pickedNumbers: Set<Int>) -> Unit = { _, _ -> },
    commandSender: TerminalCommandSender? = null,
    modifier: Modifier = Modifier,
    /** 상태가 바뀔 때마다 받는다. 보관함 자세히 보기 칸이 `itemDetail` 줄을 읽는다. */
    onStateChanged: (TerminalUiState) -> Unit = {},
) {
    val state: TerminalUiState = remember(screen.state) { decodeTerminalState(screen.state) }
    val dispatch by rememberUpdatedState(screen.dispatch)

    LaunchedEffect(state) { onStateChanged(state) }
    LaunchedEffect(state.selection.size) {
        onSelectionCountChanged(state.selection.size)
    }
    LaunchedEffect(state.itemCount, state.selection) {
        onContextChanged(state.itemCount, state.selection.map { it.number }.toSet())
    }
    DisposableEffect(commandSender) {
        // U16-A-12: 다른 탭에서 보낸 명령은 터미널 입력줄에 치던 글을 지우지 않는다.
        commandSender?.submit = { dispatch(TerminalViewAction.SubmittedPreservingInput(it)) }
        commandSender?.stageInput = { dispatch(TerminalViewAction.InputChanged(it)) }
        onDispose {
            commandSender?.submit = null
            commandSender?.stageInput = null
        }
    }

    TerminalView(
        state = state,
        onInputChange = { dispatch(TerminalViewAction.InputChanged(it)) },
        onSubmit = { dispatch(TerminalViewAction.Submitted(it)) },
        onPaste = { dispatch(TerminalViewAction.Pasted(it)) },
        onMoreRequested = { dispatch(TerminalViewAction.MoreRequested) },
        scrollToBottomTrigger = scrollToBottomTrigger,
        modifier = modifier,
        onRequestSamples = { dispatch(TerminalViewAction.SamplesRequested) },
        onReviseSubmit = { number, title, summary -> dispatch(TerminalViewAction.ReviseSubmitted(number, title, summary)) },
        onReviseCancel = { dispatch(TerminalViewAction.ReviseCancelled) },
    )
}
