package com.unwrap.grep

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.unwrap.grep.core.AuthConfig
import com.unwrap.grep.core.AuthEvents
import com.unwrap.grep.core.RibActivity
import com.unwrap.grep.core.RibTreeStarter
import com.unwrap.grep.core.SwiftBridge
import com.unwrap.grep.feature.loggedin.adapter.LoggedInTabsScreen
import com.unwrap.grep.feature.loggedin.adapter.rememberSwiftLoggedInTabsModel
import com.unwrap.grep.feature.loggedout.adapter.LOGGED_OUT_KIND
import com.unwrap.grep.feature.loggedout.adapter.LoggedOutScreen
import com.unwrap.grep.feature.share.adapter.ShareAccount
import com.unwrap.grep.feature.share.adapter.ShareFailureStore
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfig
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfigStore
import com.unwrap.grep.feature.share.adapter.shareFailureNotice
import com.unwrap.grep.feature.terminal.adapter.TERMINAL_KIND
import com.unwrap.grep.feature.terminal.adapter.TerminalCommandSender
import com.unwrap.grep.feature.terminal.adapter.TerminalScreen
import com.unwrap.grep.feature.terminal.ui.TerminalItemDetailPane
import com.unwrap.grep.feature.terminal.ui.TerminalUiState
import org.json.JSONObject

/** 전체 앱. 화면 종류를 피처 어댑터 모듈의 Composable로 잇는 곳은 여기뿐이다. */
class MainActivity : RibActivity() {
    override val startTree: RibTreeStarter = { onRender ->
        val apiBaseUrl = intent.getStringExtra(EXTRA_API_BASE_URL) ?: DEFAULT_API_BASE_URL
        val authConfig = AuthConfig(
            supabaseUrl = intent.getStringExtra(EXTRA_SUPABASE_URL).orEmpty(),
            supabaseAnonKey = intent.getStringExtra(EXTRA_SUPABASE_ANON_KEY).orEmpty(),
        )
        // 공유 받기(#227)는 이 실행 값을 받지 못해 같은 값을 저장해 둔다.
        ShareRuntimeConfigStore.save(
            applicationContext,
            ShareRuntimeConfig(apiBaseUrl, authConfig.supabaseUrl, authConfig.supabaseAnonKey),
        )
        AuthEvents.onSignedOut = { ShareAccount.clearShares(applicationContext) }
        SwiftBridge.installPlatformPorts(applicationContext, apiBaseUrl, authConfig)
        SwiftBridge.start(onRender)
    }

    @Composable
    override fun FeatureNode(node: JSONObject) {
        val id = node.getLong("id")
        when (node.getString("kind")) {
            LOGGED_OUT_KIND -> LoggedOutScreen(id)
            TERMINAL_KIND -> LoggedInHostScreen(id)
            else -> error("Unknown screen kind: ${node.getString("kind")}")
        }
    }
}

/** 터미널 화면을 하단 탭 컨테이너(MOB-001)로 감싸고 보관함·설정 탭을 잇는다. */
@Composable
private fun LoggedInHostScreen(terminalScreenId: Long) {
    val commandSender = remember(terminalScreenId) { TerminalCommandSender() }
    val model = rememberSwiftLoggedInTabsModel(sendCommand = commandSender::send, stageCommand = commandSender::stage)
    // MOB-003 규칙 6: 공유 시트가 닫힌 뒤 끝내 실패한 공유를 터미널 첫 줄에 한 번 알린다.
    val context = LocalContext.current
    val shareNotices = remember(terminalScreenId) { ShareFailureStore.take(context).map(::shareFailureNotice) }
    var terminalState by remember(terminalScreenId) { mutableStateOf(TerminalUiState()) }

    LoggedInTabsScreen(
        model = model,
        archiveDetailContent = { number ->
            TerminalItemDetailPane(state = terminalState, number = number, onCommand = model::stageInTerminal)
        },
    ) { scrollToBottomTrigger ->
        TerminalScreen(
            screenId = terminalScreenId,
            scrollToBottomTrigger = scrollToBottomTrigger,
            onContextChanged = model::updateTerminalContext,
            commandSender = commandSender,
            onStateChanged = { terminalState = it },
            notices = shareNotices,
        )
    }
}
