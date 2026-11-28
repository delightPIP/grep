package com.unwrap.grep

import android.content.Intent
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.core.content.IntentCompat
import androidx.lifecycle.lifecycleScope
import androidx.work.WorkManager
import com.unwrap.grep.feature.share.adapter.ShareItem
import com.unwrap.grep.feature.share.adapter.ShareQueue
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfigStore
import com.unwrap.grep.feature.share.adapter.shareItemFromText
import com.unwrap.grep.feature.share.adapter.shareItemLabel
import com.unwrap.grep.feature.share.adapter.shareRowState
import com.unwrap.grep.feature.share.ui.ShareRowState
import com.unwrap.grep.feature.share.ui.ShareSheet
import com.unwrap.grep.feature.share.ui.shareSheetClosesByItself
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID

/**
 * 다른 앱의 `공유`에서 그렙을 고르면 뜨는 반투명 시트(#227, ADR-AND-001, 시안 M4). 묻지 않고 대기열(#220)에 넣고
 * 결과를 보인다. 모두 끝나고 볼 것이 없으면 2초 뒤 닫히고, 시트에 손대면 멈춘다. 받는 종류: 링크·글·이미지·PDF.
 */
class ShareReceiveActivity : ComponentActivity() {
    private val rows = MutableStateFlow<List<ShareRowState>>(emptyList())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val current by rows.collectAsState()
            var touched by remember { mutableStateOf(false) }
            LaunchedEffect(current, touched) {
                if (!touched && shareSheetClosesByItself(current)) {
                    delay(AUTO_CLOSE_MILLIS)
                    finish()
                }
            }
            ShareSheet(
                rows = current,
                onClose = ::finish,
                onOpenApp = {
                    startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    finish()
                },
                onInteract = { touched = true },
            )
        }
        if (savedInstanceState == null) lifecycleScope.launch { receive(intent) }
    }

    private suspend fun receive(intent: Intent) {
        val items = withContext(Dispatchers.IO) { readItems(intent) }
        if (items.isEmpty()) {
            finish()
            return
        }
        val config = ShareRuntimeConfigStore.load(this)
        if (config == null) {
            // 앱을 한 번도 열지 않았으면 로그인도 없다. 저장하지 않고 앱 로그인으로 안내한다(ADR-AND-001 결정 3).
            rows.value = items.map { ShareRowState.NotSignedIn(shareItemLabel(it)) }
            return
        }
        val workManager = WorkManager.getInstance(applicationContext)
        val tracked: List<Flow<ShareRowState>> = items.map { item ->
            val id = ShareQueue.enqueue(applicationContext, item, config)
            combine(workManager.getWorkInfoByIdFlow(id), flowOf(isOffline())) { info, offline ->
                shareRowState(item, info, waitingForNetwork = offline)
            }
        }
        combine(tracked) { it.toList() }.collect { rows.value = it }
    }

    private fun isOffline(): Boolean {
        val connectivity = getSystemService(ConnectivityManager::class.java) ?: return false
        return connectivity.activeNetwork == null
    }

    /** 보낸 앱의 값을 저장할 것으로 나눈다. 파일은 화면이 닫혀도 쓸 수 있게 앱 캐시로 복사한다. */
    private fun readItems(intent: Intent): List<ShareItem> = when (intent.action) {
        Intent.ACTION_SEND -> {
            val stream = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
            if (stream != null) {
                listOfNotNull(copyToCache(stream))
            } else {
                listOfNotNull(
                    shareItemFromText(intent.getStringExtra(Intent.EXTRA_TEXT), intent.getStringExtra(Intent.EXTRA_SUBJECT)),
                )
            }
        }
        Intent.ACTION_SEND_MULTIPLE ->
            IntentCompat.getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java).orEmpty().mapNotNull(::copyToCache)
        else -> emptyList()
    }

    private fun copyToCache(uri: Uri): ShareItem.File? = runCatching {
        val name = displayName(uri) ?: "shared-${UUID.randomUUID()}"
        val dir = File(cacheDir, SHARE_CACHE_DIR).apply { mkdirs() }
        val target = File(dir, "${UUID.randomUUID()}-${name.replace('/', '_')}")
        contentResolver.openInputStream(uri)?.use { input -> target.outputStream().use { input.copyTo(it) } } ?: return null
        ShareItem.File(path = target.absolutePath, name = name, size = target.length())
    }.getOrNull()

    private fun displayName(uri: Uri): String? =
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }

    private companion object {
        const val AUTO_CLOSE_MILLIS = 2_000L
        const val SHARE_CACHE_DIR = "share"
    }
}
