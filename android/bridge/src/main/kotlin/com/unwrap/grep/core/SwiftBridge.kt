package com.unwrap.grep.core

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.unwrap.grep.generated.ChannelShell
import com.unwrap.grep.generated.ChannelStore

/**
 * [SwiftBridge]가 처음 쓰일 때 싣는 Swift 라이브러리 이름. 단독 실행 앱(`:bridge-demo`)만 바꾼다.
 * 데모 라이브러리는 `GrepBridge`를 통째로 품으므로 앱 하나에는 하나만 싣는다.
 */
object SwiftLibrary {
    var name = "GrepBridge"
}

/**
 * Swift 라이브러리(`libGrepBridge.so`)와의 JNI 경계. Swift 쪽 짝은 `android/swift/Sources/GrepBridge/JNI.swift`다.
 * 피처 화면과 플랫폼 포트는 모두 앱 채널([AppChannel])로 오간다. 포트는 생성된 `<Port>Shell`로 구현한다(ADR-0024·0026).
 * 공유 저장은 화면 없는 채널 세션([saveShared])으로 같은 포트를 쓴다.
 * 모든 호출은 Android UI(메인) 스레드에서 한다.
 */
object SwiftBridge {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var renderListener: ((String) -> Unit)? = null

    private var ports: PlatformPorts? = null
    private var shareFailureInbox: JsonShareFailureInbox? = null

    private var nextShareSessionID = 1L
    private val shareSessions = HashMap<Long, ShareSession>()

    /** 앱 트리가 [start]로 떠 있는지. 내려가 있고 공유 세션도 없으면 포트를 놓는다. */
    private var appRunning = false

    init {
        check(Looper.myLooper() == Looper.getMainLooper()) {
            "SwiftBridge must be loaded and attached on the Android UI (main) thread, " +
                "but was initialized on '${Thread.currentThread().name}'"
        }
        System.loadLibrary("c++_shared")
        System.loadLibrary(SwiftLibrary.name)
        check(nativeAttachMainLooper()) { "Failed to attach the Swift main queue to the main Looper" }
        Handler(Looper.getMainLooper()).postDelayed({
            check(nativeIsMainQueueDraining()) {
                "Swift @MainActor work did not run on the main Looper within ${SELF_CHECK_DELAY_MILLIS} ms"
            }
        }, SELF_CHECK_DELAY_MILLIS)
    }

    private const val SELF_CHECK_DELAY_MILLIS = 2_000L

    fun isMainQueueDraining(): Boolean = nativeIsMainQueueDraining()

    /** 전체 앱과 공유 저장이 쓰는 플랫폼 포트 다섯 가지를 만든다. [start]·[saveShared] 전에 부른다. */
    fun installPlatformPorts(context: Context, apiBaseUrl: String, authConfig: AuthConfig) {
        if (ports != null) return
        val appContext = context.applicationContext
        ports = PlatformPorts(
            httpTransport = HttpUrlConnectionTransport(apiBaseUrl),
            authService = AndroidAuthPort(appContext, authConfig),
            clipboard = AndroidClipboardPort(appContext),
            files = AndroidFilePort(),
            historyStore = SharedPrefsHistoryStore(appContext),
        )
    }

    /** 공유로 받은 파일 바이트를 파일 포트에 등록한다(#220). 포트가 아직 없으면 false. */
    fun registerFile(fileID: String, bytes: ByteArray): Boolean {
        val files = ports?.files ?: return false
        files.register(fileID, bytes)
        return true
    }

    /** 등록한 파일 바이트를 놓는다. */
    fun releaseFile(fileID: String) {
        ports?.files?.release(fileID)
    }

    /**
     * 공유로 끝내 저장하지 못한 것을 core에 넘길 통로를 둔다(MOB-003 규칙 6). [start] 전에 부른다.
     * [take]는 `[{"name":…,"reason":{"kind":…}}]`를 돌려주고, 꺼낸 것은 다시 내지 않는다.
     */
    fun installShareFailureInbox(take: () -> String) {
        if (shareFailureInbox == null) shareFailureInbox = JsonShareFailureInbox(take)
    }

    /** OAuth 콜백 딥링크를 현재 인증 포트에 넘긴다. */
    fun handleAuthRedirect(uri: Uri): Boolean = ports?.authService?.handleRedirectUri(uri) ?: false

    /** Activity가 다시 포그라운드로 돌아왔을 때 진행 중인 OAuth 취소 여부를 확인한다. */
    fun onHostResumed() {
        ports?.authService?.onHostResumed()
    }

    /** 전체 앱 RIB 트리를 시작한다. 플랫폼 포트는 앱 채널의 셸로 넘긴다. */
    fun start(onRender: (String) -> Unit) {
        renderListener = onRender
        appRunning = true
        AppChannel.useShell(appShell())
        nativeStart()
    }

    /** 다른 네이티브 시작 함수로 트리를 띄운다. 단독 실행 앱(`SwiftDemoBridge`)이 쓰고, 플랫폼 포트는 쓰지 않는다. */
    fun startWith(onRender: (String) -> Unit, nativeStart: () -> Unit) {
        renderListener = onRender
        nativeStart()
    }

    fun stop() {
        nativeStop()
        appRunning = false
        renderListener = null
        AppChannel.clear()
        shareFailureInbox = null
        // 공유 저장이 아직 포트를 쓰고 있으면 마지막 세션이 끝날 때 놓는다.
        releasePortsIfIdle()
    }

    /**
     * 공유로 받은 자료 한 건을 저장한다(#220). 앱 화면 없이 채널 세션을 하나 열어 Swift `ShareSaver`가
     * 이 포트들을 부르게 하고, 결과 JSON(`ShareSaveEncoder`)을 [onResult]로 한 번 준다.
     * `kind`는 `link`·`text`·`file`이고, 파일이면 `value`가 [registerFile]로 등록한 이름표다.
     * 포트가 없으면 null을 돌려주고 [onResult]를 부르지 않는다. 돌려준 함수를 부르면 세션을 버린다.
     */
    fun saveShared(request: ShareSaveRequest, onResult: (String) -> Unit): (() -> Unit)? {
        val ports = ports ?: return null
        val id = nextShareSessionID++
        val session = ShareSession(id, ChannelShell(authService = ports.authService, httpTransport = ports.httpTransport, filePort = ports.files), onResult)
        shareSessions[id] = session
        nativeShareSave(
            id,
            request.kind.toByteArray(Charsets.UTF_8),
            request.value.toByteArray(Charsets.UTF_8),
            request.fileName.toByteArray(Charsets.UTF_8),
            request.fileSize,
            request.idempotencyKey.toByteArray(Charsets.UTF_8),
        )
        return {
            if (shareSessions.remove(id) != null) {
                nativeShareStop(id)
                releasePortsIfIdle()
            }
        }
    }

    private fun appShell(): ChannelShell {
        val ports = ports ?: return ChannelShell(shareFailureInbox = shareFailureInbox)
        return ChannelShell(
            authService = ports.authService,
            clipboardPort = ports.clipboard,
            filePort = ports.files,
            httpTransport = ports.httpTransport,
            historyStore = ports.historyStore,
            shareFailureInbox = shareFailureInbox,
        )
    }

    /** 앱 트리도 공유 세션도 없으면 포트를 놓아, 다음 [installPlatformPorts]가 새로 만들게 한다. */
    private fun releasePortsIfIdle() {
        if (!appRunning && shareSessions.isEmpty()) uninstallPlatformPorts()
    }

    private fun uninstallPlatformPorts() {
        ports?.shutdown()
        ports = null
    }

    /** Swift가 JNI로 부른다. 루트 화면 트리(단독 실행 앱의 이벤트만 담는다). */
    @JvmStatic
    fun onRender(tree: ByteArray) {
        renderListener?.invoke(tree.toString(Charsets.UTF_8))
    }

    /** 앱 채널의 코어 → 호스트 메시지. Swift가 JNI로 부른다. */
    @JvmStatic
    fun onChannelMessage(message: ByteArray) {
        AppChannel.receive(message.toString(Charsets.UTF_8))
    }

    /** 공유 세션 채널의 코어 → 호스트 메시지. 버린 세션 것이면 무시한다. */
    @JvmStatic
    fun onShareChannelMessage(sessionID: Long, message: ByteArray) {
        shareSessions[sessionID]?.store?.send(message.toString(Charsets.UTF_8))
    }

    /** 공유 저장이 끝났다. 세션을 닫고 결과를 넘긴다. */
    @JvmStatic
    fun onShareSaveResult(sessionID: Long, result: ByteArray) {
        val session = shareSessions.remove(sessionID) ?: return
        session.onResult(result.toString(Charsets.UTF_8))
        releasePortsIfIdle()
    }

    /** 앱 채널의 호스트 → 코어 메시지. 메인 스레드에서 부른다. */
    internal fun sendChannelMessage(message: String) {
        nativeChannelReceive(message.toByteArray(Charsets.UTF_8))
    }

    private fun onMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else mainHandler.post(block)
    }

    /** 화면 없는 채널 세션 하나. 셸 기능 요청만 오가고 화면은 올라오지 않는다. */
    private class ShareSession(val id: Long, shell: ChannelShell, val onResult: (String) -> Unit) {
        val store = ChannelStore(
            receive = { message -> if (shareSessions[id] === this) nativeShareChannelReceive(id, message.toByteArray(Charsets.UTF_8)) },
            onMain = ::onMain,
            shell = shell,
        )
    }

    private external fun nativeAttachMainLooper(): Boolean
    private external fun nativeIsMainQueueDraining(): Boolean
    private external fun nativeStart()
    private external fun nativeStop()
    private external fun nativeChannelReceive(message: ByteArray)
    private external fun nativeShareSave(
        sessionID: Long,
        kind: ByteArray,
        value: ByteArray,
        fileName: ByteArray,
        fileSize: Long,
        idempotencyKey: ByteArray,
    )
    private external fun nativeShareChannelReceive(sessionID: Long, message: ByteArray)
    private external fun nativeShareStop(sessionID: Long)
}

/** 공유로 받은 자료 한 건. [SwiftBridge.saveShared]에 넘긴다. */
data class ShareSaveRequest(
    val kind: String,
    val value: String,
    val fileName: String,
    val fileSize: Long,
    val idempotencyKey: String,
)

/** 앱과 공유 저장이 함께 쓰는 플랫폼 포트(셸). */
private class PlatformPorts(
    val httpTransport: HttpUrlConnectionTransport,
    val authService: AndroidAuthPort,
    val clipboard: AndroidClipboardPort,
    val files: AndroidFilePort,
    val historyStore: SharedPrefsHistoryStore,
) {
    fun shutdown() {
        httpTransport.shutdown()
        authService.shutdown()
        files.shutdown()
    }
}
