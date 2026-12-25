package com.unwrap.grep

import android.app.Application
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.core.content.IntentCompat
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.work.WorkManager
import com.unwrap.grep.feature.share.adapter.ShareAccount
import com.unwrap.grep.feature.share.adapter.ShareHeldStore
import com.unwrap.grep.feature.share.adapter.ShareItem
import com.unwrap.grep.feature.share.adapter.ShareQueue
import com.unwrap.grep.feature.share.adapter.ShareRuntimeConfigStore
import com.unwrap.grep.feature.share.adapter.shareFileTooLarge
import com.unwrap.grep.feature.share.adapter.shareItemFromText
import com.unwrap.grep.feature.share.adapter.shareItemLabel
import com.unwrap.grep.feature.share.adapter.shareRowState
import com.unwrap.grep.feature.share.ui.ShareFailure
import com.unwrap.grep.feature.share.ui.ShareRowState
import com.unwrap.grep.feature.share.ui.ShareSheet
import com.unwrap.grep.feature.share.ui.shareSheetClosesByItself
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID

/**
 * 다른 앱의 `공유`에서 그렙을 고르면 뜨는 반투명 시트(ADR-AND-001, 시안 M4, MOB-003). 묻지 않고 대기열에 넣고 결과를 보인다.
 * 저장되거나 대기열에 넣으면 2초 뒤 닫히고, 시트에 손대면 멈춘다. 받는 종류: 링크·글과 COM-004의 파일 8종.
 * 시트가 떠 있을 때 또 공유하면 그 공유를 아래에 더하고, 화면을 돌려도 결과 줄을 잃지 않는다(#272).
 */
class ShareReceiveActivity : ComponentActivity() {
    private val model: ShareReceiveModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val rows by model.rows.collectAsState()
            var touched by remember { mutableStateOf(false) }
            LaunchedEffect(rows, touched) {
                if (!touched && shareSheetClosesByItself(rows)) {
                    delay(AUTO_CLOSE_MILLIS)
                    finish()
                }
            }
            ShareSheet(
                rows = rows,
                onClose = ::finish,
                onOpenApp = {
                    startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    finish()
                },
                onInteract = { touched = true },
                touched = touched,
                autoCloseMillis = AUTO_CLOSE_MILLIS,
            )
        }
        // 화면을 다시 만들 때(회전 등)는 받은 것을 모델이 들고 있어 다시 받지 않는다.
        // 프로세스가 죽었다 복원되면 모델이 비어 있다. 받은 것은 이미 대기열에 있으니 빈 시트를 두지 않고 닫는다.
        when {
            savedInstanceState == null -> model.receive(intent, onNothing = ::finish)
            model.isEmpty -> finish()
        }
    }

    /** `singleTask`라 시트가 떠 있을 때 온 공유는 여기로 온다. 앞 공유 아래에 더한다. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        model.receive(intent, onNothing = {})
    }

    private companion object {
        const val AUTO_CLOSE_MILLIS = 2_000L
    }
}

/** 받은 공유들과 그 대기열 상태. 화면을 다시 만들어도 남는다. */
class ShareReceiveModel(application: Application) : AndroidViewModel(application) {
    private val app = application
    private val tracked = MutableStateFlow<List<Flow<ShareRowState>>>(emptyList())

    /** 연결 상태를 계속 따른다(AOS-6: 처음 한 번만 보면 대기 문구가 틀린다). */
    private val offline: StateFlow<Boolean> = callbackFlow {
        val connectivity = app.getSystemService(ConnectivityManager::class.java)
        if (connectivity == null) {
            trySend(false)
            awaitClose {}
            return@callbackFlow
        }
        trySend(connectivity.activeNetwork == null)
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                trySend(false)
            }

            override fun onLost(network: Network) {
                trySend(connectivity.activeNetwork == null)
            }
        }
        connectivity.registerDefaultNetworkCallback(callback)
        awaitClose { connectivity.unregisterNetworkCallback(callback) }
    }.stateIn(viewModelScope, SharingStarted.Eagerly, false)

    private val rowsState = MutableStateFlow<List<ShareRowState>>(emptyList())
    val rows: StateFlow<List<ShareRowState>> = rowsState

    /** 아직 받은 것이 없는지(프로세스 복원 직후). */
    val isEmpty: Boolean get() = tracked.value.isEmpty()

    init {
        viewModelScope.launch {
            tracked.collectLatest { flows ->
                if (flows.isEmpty()) return@collectLatest
                combine(flows) { it.toList() }.collect { rowsState.value = it }
            }
        }
    }

    /** 받은 것을 나눠 대기열에 넣는다. 받을 것이 없으면 [onNothing]. */
    fun receive(intent: Intent, onNothing: () -> Unit) {
        viewModelScope.launch {
            val received = withContext(Dispatchers.IO) { readItems(intent) }
            if (received.isEmpty()) {
                if (tracked.value.isEmpty()) onNothing()
                return@launch
            }
            // 긴 글은 대기열에 넣을 때 캐시 파일로 쓰므로 IO에서 넣는다.
            tracked.value = tracked.value + withContext(Dispatchers.IO) { received.map(::track) }
        }
    }

    private fun track(received: Received): Flow<ShareRowState> {
        val item = when (received) {
            // AOS-4: 파일을 읽지 못했으면 아무 말 없이 닫지 않고 실패로 보인다.
            is Received.Unreadable -> return flowOf(ShareRowState.Failed(received.label, ShareFailure("missingFile")))
            is Received.TooLarge -> return flowOf(
                ShareRowState.Failed(received.name, ShareFailure("tooLarge", fileName = received.name, bytes = received.bytes)),
            )
            is Received.Ok -> received.item
        }
        val config = ShareRuntimeConfigStore.load(app)
        val owner = ShareAccount.current(app)
        // MOB-003 규칙 1: 로그인 전이면 저장하지 않고 대기열에도 넣지 않는다. 복사해 둔 파일은 쓸 곳이 없다.
        if (config == null || owner == null) {
            deleteCachedCopy(item)
            return flowOf(ShareRowState.NotSignedIn(shareItemLabel(item)))
        }
        // 입력이 WorkManager 한도를 넘거나 캐시에 쓰지 못해도 죽지 않고 실패로 보인다(#400).
        val id = runCatching { ShareQueue.enqueue(app, item, config, owner) }
            .getOrElse {
                deleteCachedCopy(item)
                return flowOf(ShareRowState.Failed(shareItemLabel(item), ShareFailure("missingFile")))
            }
        return combine(WorkManager.getInstance(app).getWorkInfoByIdFlow(id), offline) { info, isOffline ->
            shareRowState(item, info, waitingForNetwork = isOffline)
        }.onEach { row ->
            // MOB-003 규칙 2: 로그인 안 됨을 보였으면 저장하지 않은 것으로 끝낸다. 보존하면 로그인한 뒤 몰래 저장된다.
            if (row is ShareRowState.NotSignedIn) withContext(Dispatchers.IO) { ShareHeldStore.discard(app, id) }
        }
    }

    private fun deleteCachedCopy(item: ShareItem) {
        if (item is ShareItem.File) File(item.path).delete()
    }

    private sealed interface Received {
        data class Ok(val item: ShareItem) : Received
        data class Unreadable(val label: String) : Received
        data class TooLarge(val name: String, val bytes: Long) : Received
    }

    /** 보낸 앱의 값을 저장할 것으로 나눈다. 파일은 화면이 닫혀도 쓸 수 있게 앱 캐시로 복사한다. */
    private fun readItems(intent: Intent): List<Received> = when (intent.action) {
        Intent.ACTION_SEND -> {
            val stream = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
            if (stream != null) {
                listOf(copyToCache(stream))
            } else {
                listOfNotNull(
                    shareItemFromText(intent.getStringExtra(Intent.EXTRA_TEXT), intent.getStringExtra(Intent.EXTRA_SUBJECT))
                        ?.let(Received::Ok),
                )
            }
        }
        Intent.ACTION_SEND_MULTIPLE -> {
            val streams = IntentCompat.getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java).orEmpty()
            if (streams.isNotEmpty()) {
                streams.map(::copyToCache)
            } else {
                // md·txt 여러 개를 받으려고 `text/plain`을 받으므로, 글만 여러 개 넘기는 앱도 온다.
                intent.getCharSequenceArrayListExtra(Intent.EXTRA_TEXT).orEmpty()
                    .mapNotNull { text -> shareItemFromText(text?.toString())?.let(Received::Ok) }
            }
        }
        else -> emptyList()
    }

    private fun copyToCache(uri: Uri): Received {
        val name = runCatching { displayName(uri) }.getOrNull() ?: uri.lastPathSegment ?: "파일"
        // 상한을 넘는 파일은 복사하지도 메모리에 올리지도 않는다. 크기를 모르면 복사한 뒤에 본다.
        val announced = runCatching { announcedSize(uri) }.getOrNull()
        if (announced != null && shareFileTooLarge(announced)) return Received.TooLarge(name, announced)
        val dir = File(app.cacheDir, ShareAccount.SHARE_CACHE_DIR)
        val target = File(dir, "${UUID.randomUUID()}-${name.replace('/', '_')}")
        return runCatching {
            dir.mkdirs()
            val input = app.contentResolver.openInputStream(uri) ?: return Received.Unreadable(name)
            input.use { source -> target.outputStream().use { source.copyTo(it) } }
            // 크기를 알리지 않은 파일도 작업자가 통째로 메모리에 올리기 전에 여기서 거른다.
            if (shareFileTooLarge(target.length())) {
                val bytes = target.length()
                target.delete()
                return Received.TooLarge(name, bytes)
            }
            Received.Ok(ShareItem.File(path = target.absolutePath, name = name, size = target.length()))
        }.getOrElse {
            // 복사하다 멈춘 조각을 남기지 않는다.
            target.delete()
            Received.Unreadable(name)
        }
    }

    private fun displayName(uri: Uri): String? = queryColumn(uri, OpenableColumns.DISPLAY_NAME) { cursor -> cursor.getString(0) }

    /** 보낸 앱이 알린 크기. 알리지 않으면 null. */
    private fun announcedSize(uri: Uri): Long? =
        queryColumn(uri, OpenableColumns.SIZE) { cursor -> if (cursor.isNull(0)) null else cursor.getLong(0) }

    private fun <T> queryColumn(uri: Uri, column: String, read: (android.database.Cursor) -> T?): T? =
        app.contentResolver.query(uri, arrayOf(column), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) read(cursor) else null
        }
}
