package com.unwrap.grep.core

import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Base64
import androidx.browser.customtabs.CustomTabsIntent
import com.unwrap.grep.generated.AuthProvider
import com.unwrap.grep.generated.AuthServiceError
import com.unwrap.grep.generated.AuthServiceShell
import com.unwrap.grep.generated.ShellResult
import com.unwrap.grep.generated.SignInFailureReason
import com.unwrap.grep.generated.SignInResult
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** Supabase OAuth 설정. `supabaseUrl`과 `supabaseAnonKey`가 비어 있으면 외부 로그인을 열 수 없다. */
data class AuthConfig(
    val supabaseUrl: String,
    val supabaseAnonKey: String,
    val redirectUri: String = DEFAULT_REDIRECT_URI,
) {
    val isConfigured: Boolean
        get() = supabaseUrl.isNotBlank() && supabaseAnonKey.isNotBlank()

    companion object {
        /** iOS(`WebAuthService`)와 같은 돌아올 주소. Supabase Redirect URLs에 있는 값이다. */
        const val DEFAULT_REDIRECT_URI = "grep://auth-callback"
    }
}

/**
 * 사용자가 로그아웃한 것을 앱의 다른 부분에 알린다. 공유 대기열이 이 기기의 공유를 지운다(MOB-003 규칙 7).
 * 세션이 만료된 것은 알리지 않는다. 공유를 남겨 두었다가 다시 로그인하면 올린다(규칙 9).
 * `:bridge`는 공유 모듈을 모르므로 조립 쪽(`MainActivity`)이 넣는다.
 */
object AuthEvents {
    @Volatile
    var onSignedOut: (() -> Unit)? = null
}

/** 세션 저장소 추상화. 단위 테스트에서 SharedPreferences 없이 검증한다. */
interface AuthSessionStorage {
    fun load(): StoredSession?
    fun save(session: StoredSession)
    fun clear()
}

data class StoredSession(
    val accessToken: String,
    val refreshToken: String,
    val expiresAtEpochSeconds: Long,
)

class SharedPrefsAuthSessionStorage(
    private val prefs: SharedPreferences,
) : AuthSessionStorage {
    constructor(context: Context) : this(context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE))

    override fun load(): StoredSession? {
        val access = prefs.getString(KEY_ACCESS_TOKEN, null)?.takeIf { it.isNotEmpty() } ?: return null
        val refresh = prefs.getString(KEY_REFRESH_TOKEN, null) ?: ""
        val expiresAt = prefs.getLong(KEY_EXPIRES_AT, 0L)
        return StoredSession(access, refresh, expiresAt)
    }

    override fun save(session: StoredSession) {
        prefs.edit()
            .putString(KEY_ACCESS_TOKEN, session.accessToken)
            .putString(KEY_REFRESH_TOKEN, session.refreshToken)
            .putLong(KEY_EXPIRES_AT, session.expiresAtEpochSeconds)
            .apply()
    }

    override fun clear() {
        prefs.edit()
            .remove(KEY_ACCESS_TOKEN)
            .remove(KEY_REFRESH_TOKEN)
            .remove(KEY_EXPIRES_AT)
            .apply()
    }

    companion object {
        /** 이 이름의 저장소는 백업·기기 간 전송에서 뺀다(앱 `res/xml`의 규칙 파일, `BackupRulesTest`). */
        const val PREFS_NAME = "grep_auth_session"
        private const val KEY_ACCESS_TOKEN = "access_token"
        private const val KEY_REFRESH_TOKEN = "refresh_token"
        private const val KEY_EXPIRES_AT = "expires_at"
    }
}

/**
 * core `AuthService`의 셸 처리(ACC-001, ADR-BCK-006, ADR-0024).
 * Supabase GoTrue PKCE OAuth 흐름으로 로그인하고, 만료된 접근 토큰은 갱신 토큰으로 조용히 새로 받는다.
 */
class AndroidAuthPort(
    private val config: AuthConfig,
    private val storage: AuthSessionStorage,
    private val openBrowser: (Uri) -> Boolean,
    private val nowEpochSeconds: () -> Long = { System.currentTimeMillis() / 1000L },
    private val executor: ExecutorService = Executors.newCachedThreadPool(),
    private val postToMain: (() -> Unit) -> Unit = defaultMainPoster(),
    private val postDelayedToMain: (Long, () -> Unit) -> Unit = defaultMainDelayedPoster(),
) : AuthServiceShell {
    constructor(context: Context, config: AuthConfig) : this(
        config = config,
        storage = SharedPrefsAuthSessionStorage(context.applicationContext),
        openBrowser = { uri -> openSignInPage(context, uri) },
    )

    private class PendingSignIn(
        val codeVerifier: String,
        val reply: (ShellResult<SignInResult, AuthServiceError>) -> Unit,
    ) {
        fun finish(result: SignInResult) = reply(ShellResult.Success(result))
    }

    private var pendingSignIn: PendingSignIn? = null

    /** 진행 중인 갱신을 기다리는 답. 갱신 요청은 한 번에 하나만 보낸다. 메인 스레드에서만 만진다. */
    private var refreshWaiters: MutableList<(ShellResult<String?, AuthServiceError>) -> Unit>? = null

    /** 로그인·로그아웃마다 올린다. 그 전에 시작한 갱신의 응답은 버린다. */
    private var sessionGeneration = 0

    override fun signIn(provider: AuthProvider, reply: (ShellResult<SignInResult, AuthServiceError>) -> Unit) {
        if (!config.isConfigured) return reply(ShellResult.Success(SignInResult.Failed(reason = SignInFailureReason.Denied)))
        val verifier = generateCodeVerifier()
        val challenge = codeChallengeS256(verifier)
        val authorizeUrl = buildAuthorizeUrl(config, provider.rawValue, challenge)
        // 앞선 로그인이 아직 끝나지 않았으면 취소로 끝낸다.
        pendingSignIn?.finish(SignInResult.Cancelled)
        val pending = PendingSignIn(verifier, reply)
        pendingSignIn = pending
        if (!openBrowser(Uri.parse(authorizeUrl))) {
            pendingSignIn = null
            pending.finish(SignInResult.Failed(reason = SignInFailureReason.Denied))
        }
    }

    /** `MainActivity.onNewIntent`로 들어온 OAuth 콜백 URI를 처리한다. */
    fun handleRedirectUri(uri: Uri): Boolean {
        val pending = pendingSignIn ?: return false
        val redirect = Uri.parse(config.redirectUri)
        if (uri.scheme != redirect.scheme || uri.host != redirect.host) return false
        pendingSignIn = null

        val error = uri.getQueryParameter("error")
        if (error == "access_denied") {
            pending.finish(SignInResult.Cancelled)
            return true
        }
        val code = uri.getQueryParameter("code")
        if (!error.isNullOrEmpty() || code.isNullOrEmpty()) {
            pending.finish(SignInResult.Failed(reason = SignInFailureReason.Denied))
            return true
        }

        executor.submit {
            val result = runCatching { exchangePkceCode(code, pending.codeVerifier) }
            postToMain {
                result.fold(
                    onSuccess = { session ->
                        sessionGeneration++
                        storage.save(session)
                        pending.finish(SignInResult.Success)
                    },
                    onFailure = { throwable ->
                        pending.finish(SignInResult.Failed(reason = mapFailureReason(throwable)))
                    },
                )
            }
        }
        return true
    }

    /** 브라우저에서 콜백 없이 앱으로 돌아오면 사용자가 취소한 것으로 본다(ACC-001 규칙 8). */
    fun onHostResumed() {
        val snapshot = pendingSignIn ?: return
        postDelayedToMain(CANCEL_GRACE_MILLIS) {
            val current = pendingSignIn ?: return@postDelayedToMain
            if (current === snapshot) {
                pendingSignIn = null
                current.finish(SignInResult.Cancelled)
            }
        }
    }

    /** 이 기기에서만 로그아웃한다(ACC-002 규칙 3). */
    override fun signOut(reply: (ShellResult<Unit, AuthServiceError>) -> Unit) =
        endSession(LOGOUT_SCOPE_LOCAL, isSignOut = true, reply)

    /** 서버가 거부해 끝난 세션을 지운다. 사용자가 로그아웃한 것이 아니어서 [AuthEvents.onSignedOut]을 부르지 않는다(MOB-003 규칙 9). */
    override fun clearExpiredSession(reply: (ShellResult<Unit, AuthServiceError>) -> Unit) =
        endSession(LOGOUT_SCOPE_LOCAL, isSignOut = false, reply)

    /**
     * 서버의 모든 갱신 토큰을 끊은 뒤에 이 기기의 세션을 지운다(ACC-002 규칙 4).
     * 끊지 못하면 세션을 그대로 두고 실패로 답해, 다시 칠 수 있게 한다.
     */
    override fun signOutEverywhere(reply: (ShellResult<Unit, AuthServiceError>) -> Unit) {
        val existing = storage.load()
        if (existing == null || !config.isConfigured) return endSession(LOGOUT_SCOPE_GLOBAL, isSignOut = true, reply)
        executor.submit {
            val revoked = runCatching { revokeSession(existing.accessToken, LOGOUT_SCOPE_GLOBAL) }
                .recoverCatching { error ->
                    // supabase-js `signOut`과 같이, 접근 토큰이 이미 거절되면 끝난 세션으로 본다.
                    if ((error as? AuthDeniedException)?.status !in ENDED_SESSION_STATUSES) throw error
                }
                .isSuccess
            postToMain {
                if (!revoked) return@postToMain reply(ShellResult.Failure(AuthServiceError.Unreachable))
                sessionGeneration++
                storage.clear()
                AuthEvents.onSignedOut?.invoke()
                reply(ShellResult.Success(Unit))
            }
        }
    }

    /** 이 기기의 세션을 지우고 서버에 폐기를 알린다. [isSignOut]은 사용자가 로그아웃한 것인지다. */
    private fun endSession(scope: String, isSignOut: Boolean, reply: (ShellResult<Unit, AuthServiceError>) -> Unit) {
        val existing = storage.load()
        sessionGeneration++
        storage.clear()
        if (isSignOut) AuthEvents.onSignedOut?.invoke()
        if (existing == null || !config.isConfigured) return reply(ShellResult.Success(Unit))
        executor.submit {
            runCatching { revokeSession(existing.accessToken, scope) }
            postToMain { reply(ShellResult.Success(Unit)) }
        }
    }

    override fun accessToken(reply: (ShellResult<String?, AuthServiceError>) -> Unit) {
        val session = storage.load() ?: return reply(ShellResult.Success(null))
        if (session.expiresAtEpochSeconds > nowEpochSeconds() + REFRESH_LEEWAY_SECONDS) {
            return reply(ShellResult.Success(session.accessToken))
        }
        if (session.refreshToken.isBlank() || !config.isConfigured) {
            storage.clear()
            return reply(ShellResult.Success(null))
        }
        refreshWaiters?.let { waiting ->
            waiting += reply
            return
        }
        val waiters = mutableListOf(reply)
        refreshWaiters = waiters
        val generation = sessionGeneration
        executor.submit {
            val outcome = refresh(session.refreshToken)
            postToMain {
                refreshWaiters = null
                val token = when {
                    // 갱신하는 사이 로그아웃했거나 다시 로그인했다. 늦게 온 응답으로 세션을 바꾸지 않는다.
                    generation != sessionGeneration -> storage.load()?.accessToken
                    outcome is RefreshOutcome.Refreshed -> {
                        storage.save(outcome.session)
                        outcome.session.accessToken
                    }
                    outcome is RefreshOutcome.Rejected -> {
                        storage.clear()
                        null
                    }
                    // 일시적으로 갱신하지 못했다. 세션을 남기고 마지막 토큰을 돌려준다(iOS와 같다).
                    else -> session.accessToken
                }
                waiters.forEach { it(ShellResult.Success(token)) }
            }
        }
    }

    private sealed interface RefreshOutcome {
        data class Refreshed(val session: StoredSession) : RefreshOutcome

        /** 서버가 갱신 토큰을 거절했다. 로그인 만료다(ACC-001 규칙 6). */
        data object Rejected : RefreshOutcome

        /** 연결 끊김, 시간 초과, 5xx, 429·408, 읽지 못한 응답. 다음 요청 때 다시 갱신한다. */
        data object Unavailable : RefreshOutcome
    }

    private fun refresh(refreshToken: String): RefreshOutcome = try {
        RefreshOutcome.Refreshed(refreshSession(refreshToken))
    } catch (e: AuthDeniedException) {
        val status = e.status
        if (status != null && status in 400..499 && status !in RETRYABLE_STATUSES) {
            RefreshOutcome.Rejected
        } else {
            RefreshOutcome.Unavailable
        }
    } catch (e: Exception) {
        RefreshOutcome.Unavailable
    }

    fun shutdown() {
        pendingSignIn?.finish(SignInResult.Cancelled)
        pendingSignIn = null
        executor.shutdownNow()
    }

    private fun exchangePkceCode(code: String, codeVerifier: String): StoredSession {
        val payload = JSONObject()
            .put("auth_code", code)
            .put("code_verifier", codeVerifier)
            .toString()
        val response = postAuthJson("/auth/v1/token?grant_type=pkce", payload, bearerToken = null)
        return parseSession(response)
    }

    private fun refreshSession(refreshToken: String): StoredSession {
        val payload = JSONObject().put("refresh_token", refreshToken).toString()
        val response = postAuthJson("/auth/v1/token?grant_type=refresh_token", payload, bearerToken = null)
        return parseSession(response)
    }

    /** Supabase는 `scope`가 없으면 `global`로 처리하므로 범위를 늘 적는다. */
    private fun revokeSession(accessToken: String, scope: String) {
        postAuthJson("/auth/v1/logout?scope=$scope", "{}", bearerToken = accessToken)
    }

    private fun postAuthJson(path: String, body: String, bearerToken: String?): JSONObject {
        val base = config.supabaseUrl.trimEnd('/')
        val connection = URL(base + path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = TIMEOUT_MILLIS
            connection.readTimeout = TIMEOUT_MILLIS
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            connection.setRequestProperty("apikey", config.supabaseAnonKey)
            if (bearerToken != null) {
                connection.setRequestProperty("Authorization", "Bearer $bearerToken")
            }
            connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            val status = connection.responseCode
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val text = stream?.use { it.readBytes().toString(Charsets.UTF_8) } ?: ""
            if (status !in 200..299) {
                throw AuthDeniedException("Auth request failed with status $status", status)
            }
            return if (text.isBlank()) JSONObject() else JSONObject(text)
        } finally {
            connection.disconnect()
        }
    }

    private fun parseSession(json: JSONObject): StoredSession {
        val accessToken = json.optString("access_token")
        if (accessToken.isBlank()) throw AuthDeniedException("Missing access_token")
        val refreshToken = json.optString("refresh_token")
        val expiresIn = json.optLong("expires_in", DEFAULT_EXPIRES_IN_SECONDS)
        val expiresAt = json.optLong("expires_at", nowEpochSeconds() + expiresIn)
        return StoredSession(accessToken, refreshToken, expiresAt)
    }

    private fun mapFailureReason(error: Throwable): SignInFailureReason = when (error) {
        is AuthDeniedException -> SignInFailureReason.Denied
        is SocketTimeoutException -> SignInFailureReason.TimedOut
        else -> SignInFailureReason.Disconnected
    }

    private class AuthDeniedException(message: String, val status: Int? = null) : Exception(message)

    companion object {
        private const val CANCEL_GRACE_MILLIS = 1_500L
        private const val REFRESH_LEEWAY_SECONDS = 30L
        private const val DEFAULT_EXPIRES_IN_SECONDS = 3_600L
        private const val TIMEOUT_MILLIS = 10_000
        private val RETRYABLE_STATUSES = setOf(408, 429)
        private const val LOGOUT_SCOPE_LOCAL = "local"
        private const val LOGOUT_SCOPE_GLOBAL = "global"

        /** 로그아웃 요청에서 이미 끝난 세션으로 보는 응답(401·403·404). */
        private val ENDED_SESSION_STATUSES = setOf(401, 403, 404)

        internal fun buildAuthorizeUrl(config: AuthConfig, provider: String, challenge: String): String {
            val base = config.supabaseUrl.trimEnd('/')
            val encodedProvider = URLEncoder.encode(provider, "UTF-8")
            val encodedRedirect = URLEncoder.encode(config.redirectUri, "UTF-8")
            val encodedChallenge = URLEncoder.encode(challenge, "UTF-8")
            // iOS와 같이 Google은 계정을 고르게 한다.
            val prompt = if (provider == "google") "&prompt=select_account" else ""
            return "$base/auth/v1/authorize?provider=$encodedProvider&redirect_to=$encodedRedirect" +
                "&code_challenge=$encodedChallenge&code_challenge_method=S256$prompt"
        }

        internal fun generateCodeVerifier(): String {
            val bytes = ByteArray(32)
            SecureRandom().nextBytes(bytes)
            return Base64.encodeToString(bytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
        }

        internal fun codeChallengeS256(verifier: String): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(verifier.toByteArray(Charsets.US_ASCII))
            return Base64.encodeToString(digest, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
        }
    }
}

private fun defaultMainDelayedPoster(): (Long, () -> Unit) -> Unit {
    val main = Handler(Looper.getMainLooper())
    return { delayMillis, block -> main.postDelayed(block, delayMillis) }
}

/**
 * 로그인 페이지를 앱 위 Custom Tabs로 연다. 크롬 앱으로 넘어가지 않고, 로그인이 끝나 `grep://auth-callback`으로
 * 돌아오면 앱이 다시 앞에 온다. Custom Tabs를 지원하는 브라우저가 없으면 기본 브라우저로 연다.
 * Google은 앱 안 WebView 로그인을 막으므로 브라우저 탭을 쓴다.
 */
private fun openSignInPage(context: Context, uri: Uri): Boolean {
    val customTab = runCatching {
        CustomTabsIntent.Builder().setShowTitle(true).build().apply {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }.launchUrl(context, uri)
    }
    if (customTab.isSuccess) return true
    return runCatching {
        context.startActivity(Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }.isSuccess
}
