package com.unwrap.grep.feature.loggedin.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex

/** MOB-001 규칙 1·3: 왼쪽부터 터미널·보관함·설정 3탭. 앱을 열면 늘 터미널 탭에서 시작한다. */
enum class LoggedInTab(val label: String, val iconGlyph: String) {
    TERMINAL("터미널", ">_"),
    ARCHIVE("보관함", "[]"),
    SETTINGS("설정", "::"),
}

/** MOB-001 규칙 4: 키보드·시트·고르기 중에는 탭바를 숨긴다. */
fun shouldShowBottomTabBar(
    isKeyboardVisible: Boolean,
    isSelecting: Boolean,
    isModalPresented: Boolean,
): Boolean = !isKeyboardVisible && !isSelecting && !isModalPresented

/**
 * 보고 있는 탭을 다시 눌렀을 때만 [onReselect]를 돌린다(MOB-001 규칙 8).
 * 화면이 컴포지션에 다시 들어올 때(탭을 옮겼다 돌아옴, 자세히 보기를 닫음)는 돌리지 않아 보던 위치가 남는다(규칙 6).
 */
@Composable
internal fun ReselectEffect(trigger: Int, onReselect: suspend () -> Unit) {
    val enteredWith = remember { trigger }
    LaunchedEffect(trigger) {
        if (trigger != enteredWith) onReselect()
    }
}

object LoggedInTabTags {
    const val TAB_BAR = "loggedInTabBar"
    fun tab(tab: LoggedInTab): String = "loggedInTab_${tab.name.lowercase()}"
}

/**
 * 로그인 후 하단 탭 컨테이너(MOB-001).
 * - 탭을 옮겨도 터미널 컴포지션을 유지해 출력 기록과 입력 내용을 보존한다(MOB-001 규칙 6).
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun LoggedInTabContainer(
    selectedTab: LoggedInTab,
    onSelectTab: (LoggedInTab) -> Unit,
    isSelecting: Boolean,
    terminalContent: @Composable () -> Unit,
    archiveContent: @Composable () -> Unit,
    settingsContent: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    isModalPresented: Boolean = false,
    onReselect: (LoggedInTab) -> Unit = {},
    onClearSelection: () -> Unit = {},
) {
    // U16-A-07: 뒤로 가기를 단계별로 되돌린다(고르기 중 → 선택 비우기, 보관함·설정 → 터미널).
    BackHandler(enabled = isSelecting || selectedTab != LoggedInTab.TERMINAL) {
        if (isSelecting) onClearSelection() else onSelectTab(LoggedInTab.TERMINAL)
    }
    val isKeyboardVisible = WindowInsets.isImeVisible
    val showTabBar = shouldShowBottomTabBar(
        isKeyboardVisible = isKeyboardVisible,
        isSelecting = isSelecting,
        isModalPresented = isModalPresented,
    )

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(LoggedInPalette.Surface),
    ) {
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                // 탭바가 하단 시스템 바 여백을 차지하는 동안에는 탭 내용이 그 여백을 또 띄우지 않게 한다.
                .then(if (showTabBar) Modifier.consumeWindowInsets(WindowInsets.navigationBars) else Modifier),
        ) {
            // 터미널은 항상 컴포지션에 유지해 탭 전환 시 상태 보존(MOB-001 규칙 6)
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .zIndex(if (selectedTab == LoggedInTab.TERMINAL) 1f else 0f)
                    .graphicsLayer { alpha = if (selectedTab == LoggedInTab.TERMINAL) 1f else 0f },
            ) {
                terminalContent()
            }

            if (selectedTab == LoggedInTab.ARCHIVE) {
                CoveringTab(archiveContent)
            } else if (selectedTab == LoggedInTab.SETTINGS) {
                CoveringTab(settingsContent)
            }
        }

        if (showTabBar) {
            BottomTabBar(
                selectedTab = selectedTab,
                onSelect = { tab ->
                    if (tab == selectedTab) onReselect(tab) else onSelectTab(tab)
                },
            )
        }
    }
}

/**
 * 터미널을 덮는 탭 자리(U16-A-10). 터미널은 투명해도 컴포지션에 남아 있어서, 여기에 터치를 받는 것이 없는 곳(머리줄, 고르기 막대의
 * 빈 곳)을 누르면 Compose가 아래 터미널로 터치를 넘긴다. 빈 `pointerInput`이 그 터치를 여기서 멈춘다(Material `Surface`와 같다).
 */
@Composable
private fun CoveringTab(content: @Composable () -> Unit) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .zIndex(2f)
            .background(LoggedInPalette.Surface)
            .pointerInput(Unit) {},
    ) {
        content()
    }
}

@Composable
private fun BottomTabBar(
    selectedTab: LoggedInTab,
    onSelect: (LoggedInTab) -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(LoggedInPalette.SurfaceRaised)
            .navigationBarsPadding()
            .testTag(LoggedInTabTags.TAB_BAR),
    ) {
        HorizontalDivider(thickness = 1.dp, color = LoggedInPalette.Line)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 52.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            LoggedInTab.entries.forEach { tab ->
                val active = tab == selectedTab
                val contentColor = if (active) LoggedInPalette.Prompt else LoggedInPalette.InkMuted
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 48.dp)
                        .selectable(selected = active, role = Role.Tab) { onSelect(tab) }
                        .padding(vertical = 6.dp)
                        .testTag(LoggedInTabTags.tab(tab)),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    Text(
                        text = tab.iconGlyph,
                        color = contentColor,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                        // 아이콘 글자(`>_` 등)는 TalkBack이 읽지 않는다. 탭 이름만 읽는다.
                        modifier = Modifier.clearAndSetSemantics {},
                    )
                    Text(
                        text = tab.label,
                        color = contentColor,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.sp,
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                    )
                }
            }
        }
    }
}
