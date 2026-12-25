package com.unwrap.grep

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.unwrap.grep.core.AuthConfig
import com.unwrap.grep.core.AuthEvents
import com.unwrap.grep.core.RibActivity
import com.unwrap.grep.core.RibTreeStarter
import com.unwrap.grep.core.SwiftBridge
import com.unwrap.grep.feature.loggedin.adapter.LoggedInTabsScreen
import com.unwrap.grep.feature.loggedin.adapter.rememberChannelLoggedInTabsModel
import com.unwrap.grep.feature.loggedout.adapter.LoggedOutScreen
import com.unwrap.grep.feature.share.adapter.ShareAccount
import com.unwrap.grep.feature.share.adapter.ShareFailureStore
import com.unwrap.grep.feature.share.adapter.ShareHeldStore
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfig
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfigStore
import com.unwrap.grep.feature.share.adapter.takeAsViewJson
import com.unwrap.grep.feature.terminal.adapter.TerminalCommandSender
import com.unwrap.grep.feature.terminal.adapter.TerminalScreen
import com.unwrap.grep.feature.terminal.ui.TerminalItemDetailPane
import com.unwrap.grep.feature.terminal.ui.TerminalUiState
import com.unwrap.grep.generated.ArchiveChannelScreen
import com.unwrap.grep.generated.ChannelScreen
import com.unwrap.grep.generated.LoggedOutChannelScreen
import com.unwrap.grep.generated.SettingsChannelScreen
import com.unwrap.grep.generated.TerminalChannelScreen

/** 실행 인텐트 값, 없으면 빌드 값. 둘 다 비면 null. */
private fun android.app.Activity.launchConfig(extra: String, built: String): String? =
    intent.getStringExtra(extra)?.takeIf { it.isNotBlank() } ?: built.takeIf { it.isNotBlank() }

/** 전체 앱. 화면 종류를 피처 어댑터 모듈의 Composable로 잇는 곳은 여기뿐이다. */
class MainActivity : RibActivity() {
    override val startTree: RibTreeStarter = { onRender ->
        // 실행 값(개발용 `am start --es`)이 먼저, 없으면 빌드 값(local.properties), 그것도 없으면 로컬 서버(iOS와 같은 차례).
        // 아이콘이나 공유 시트 `앱 열기`로 열면 실행 값이 없다.
        val apiBaseUrl = launchConfig(EXTRA_API_BASE_URL, BuildConfig.GREP_API_BASE_URL) ?: DEFAULT_API_BASE_URL
        val authConfig = AuthConfig(
            supabaseUrl = launchConfig(EXTRA_SUPABASE_URL, BuildConfig.GREP_SUPABASE_URL).orEmpty(),
            supabaseAnonKey = launchConfig(EXTRA_SUPABASE_ANON_KEY, BuildConfig.GREP_SUPABASE_PUBLISHABLE_KEY).orEmpty(),
        )
        // 공유 받기(#227)는 이 실행 값을 받지 못해 같은 값을 저장해 둔다.
        ShareRuntimeConfigStore.save(
            applicationContext,
            ShareRuntimeConfig(apiBaseUrl, authConfig.supabaseUrl, authConfig.supabaseAnonKey),
        )
        AuthEvents.onSignedOut = { ShareAccount.clearShares(applicationContext) }
        // core가 터미널을 열 때(앱 시작, 로그인 직후) 부른다. 세션이 사라져 보존한 공유도 이때 다시 올린다(MOB-003 규칙 9).
        SwiftBridge.installShareFailureInbox {
            ShareHeldStore.release(applicationContext)
            ShareFailureStore.takeAsViewJson(applicationContext, ShareAccount.current(applicationContext))
        }
        SwiftBridge.installPlatformPorts(applicationContext, apiBaseUrl, authConfig)
        SwiftBridge.start(onRender)
    }

    @Composable
    override fun FeatureScreen(screen: ChannelScreen) {
        when (screen) {
            is LoggedOutChannelScreen -> LoggedOutScreen(screen)
            is TerminalChannelScreen -> LoggedInHostScreen(screen)
            // 보관함·설정은 터미널 자리(`TerminalSlots`)의 화면이라 탭 컨테이너가 그린다.
            is ArchiveChannelScreen, is SettingsChannelScreen -> Unit
        }
    }
}

/** 터미널 화면을 하단 탭 컨테이너(MOB-001)로 감싸고 보관함·설정 탭을 잇는다. */
@Composable
private fun LoggedInHostScreen(terminal: TerminalChannelScreen) {
    val commandSender = remember { TerminalCommandSender() }
    val model = rememberChannelLoggedInTabsModel(
        terminalScreenId = terminal.screenId,
        slots = terminal.slots,
        sendCommand = commandSender::send,
        stageCommand = commandSender::stage,
    )
    var terminalState by remember { mutableStateOf(TerminalUiState()) }

    LoggedInTabsScreen(
        model = model,
        hasPendingConfirm = terminalState.pendingConfirm != null,
        archiveDetailContent = { number ->
            TerminalItemDetailPane(state = terminalState, number = number, onCommand = model::stageInTerminal)
        },
    ) { scrollToBottomTrigger ->
        TerminalScreen(
            screen = terminal,
            scrollToBottomTrigger = scrollToBottomTrigger,
            onContextChanged = model::updateTerminalContext,
            commandSender = commandSender,
            onStateChanged = { terminalState = it },
        )
    }
}
