package com.unwrap.grep.core

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import com.unwrap.grep.generated.ChannelScreen
import org.json.JSONObject

/** 트리를 시작하는 방법. 전체 앱과 단독 실행 앱이 서로 다르게 넘긴다. */
typealias RibTreeStarter = (onRender: (String) -> Unit) -> Unit

/**
 * Swift RIB 트리를 소유하는 ViewModel. 화면 회전에도 트리를 유지하고, 화면을 완전히 떠날 때 내린다.
 * Swift가 보낸 루트 화면 트리(JSON, 데모 이벤트만 담는다)를 Compose 상태로 들고 있다. 피처 화면은 [AppChannel]이 든다.
 */
class RibTreeViewModel(
    start: RibTreeStarter,
) : ViewModel() {
    var tree: JSONObject by mutableStateOf(JSONObject())
        private set

    init {
        start { tree = JSONObject(it) }
    }

    override fun onCleared() {
        SwiftBridge.stop()
    }
}

/**
 * Swift RIB 트리 하나를 그리는 Activity의 기반. 전체 앱과 피처별 단독 실행 앱이 상속한다.
 */
abstract class RibActivity : ComponentActivity() {
    protected abstract val startTree: RibTreeStarter

    /** 채널 화면 하나를 피처 어댑터로 그린다. 자식이 있는 피처는 [ChannelScreenView]로 자식을 다시 그린다(ADR-0041). */
    @Composable
    protected abstract fun FeatureScreen(screen: ChannelScreen)

    private val viewModel: RibTreeViewModel by lazy {
        val start = startTree
        ViewModelProvider(
            this,
            object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T =
                    RibTreeViewModel(start) as T
            },
        )[RibTreeViewModel::class.java]
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.data?.let(SwiftBridge::handleAuthRedirect)
        setContent {
            MaterialTheme(colorScheme = GrepDarkColorScheme) {
                val content: @Composable (ChannelScreen) -> Unit = { FeatureScreen(it) }
                Surface(modifier = Modifier.fillMaxSize(), color = Color(0xFF0B0D10)) {
                    CompositionLocalProvider(LocalChannelScreenContent provides content) { RootNode(viewModel.tree) }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.data?.let(SwiftBridge::handleAuthRedirect)
    }

    override fun onResume() {
        super.onResume()
        SwiftBridge.onHostResumed()
    }

    @Composable
    private fun RootNode(node: JSONObject) {
        val event = node.optString("event").takeIf { node.has("event") }
        val roots = AppChannel.roots
        if (event == null) {
            roots.forEach { ChannelScreenView(it) }
            return
        }
        Column(Modifier.fillMaxSize()) {
            Column(Modifier.weight(1f)) { roots.forEach { ChannelScreenView(it) } }
            Text(
                event,
                style = MaterialTheme.typography.bodySmall,
                modifier = Modifier.padding(16.dp).testTag(HostTags.DEMO_EVENT),
            )
        }
    }

    companion object {
        const val EXTRA_API_BASE_URL: String = "apiBaseUrl"
        const val EXTRA_SUPABASE_URL: String = "supabaseUrl"
        const val EXTRA_SUPABASE_ANON_KEY: String = "supabaseAnonKey"
        const val EXTRA_DEMO_SCENARIO: String = "demoScenario"
        const val DEFAULT_API_BASE_URL: String = "http://10.0.2.2:8080"
    }
}

private val GrepDarkColorScheme = darkColorScheme(
    background = Color(0xFF0B0D10),
    surface = Color(0xFF14171C),
    onBackground = Color(0xFFE7E9EC),
    onSurface = Color(0xFFE7E9EC),
    primary = Color(0xFF7FE0A3),
    secondary = Color(0xFF86C8FF),
    error = Color(0xFFFF8F86),
)

/** Swift `HostScreenKind`와 같은 문자열. */
object HostKind {
    const val ROOT = "root"
}

object HostTags {
    const val DEMO_EVENT = "demoEvent"
}
