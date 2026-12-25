package com.unwrap.grep.feature.share.adapter

import android.content.Context
import com.unwrap.grep.core.SharedPrefsAuthSessionStorage
import org.json.JSONObject
import java.io.File
import java.util.Base64

/**
 * 공유가 어느 계정 것인지(MOB-003 규칙 1·7). 앱과 같은 세션 저장소의 접근 토큰(JWT)에서 `sub`를 읽는다.
 * 토큰이 없으면 로그인 전이다.
 */
object ShareAccount {
    /** 지금 로그인한 계정의 `sub`. 로그인 전이면 null. */
    fun current(context: Context): String? =
        SharedPrefsAuthSessionStorage(context.applicationContext).load()?.accessToken?.let(::jwtSubject)

    /**
     * 로그아웃하면 이 기기의 공유 대기열(보존한 것 포함)과 공유로 받아 둔 파일, 다음에 알릴 실패를 지운다(규칙 7).
     * 사용자가 로그아웃할 때만 불린다(`AuthEvents.onSignedOut`). 세션이 만료되면 불리지 않아 모두 남는다(규칙 9).
     * 다른 계정으로 바뀐 뒤 실행되는 작업은 작업자가 계정을 비교해 버린다.
     */
    fun clearShares(context: Context) {
        ShareQueue.cancelAll(context)
        ShareHeldStore.clear(context)
        filesDirectory(context).deleteRecursively()
        // 앞 버전이 캐시에 둔 파일.
        File(context.cacheDir, FILES_DIR).deleteRecursively()
        ShareFailureStore.clear(context)
    }

    /**
     * 공유로 받은 파일과 긴 글을 두는 폴더. 캐시는 저장 공간이 모자라면 OS가 지워, 다시 로그인할 때까지 보존하지 못한다(규칙 9).
     * shortcut: 받다가 앱이 죽어 남은 파일은 로그아웃할 때 폴더째 지운다, 쌓이는 것이 보이면 앱을 열 때 정리한다.
     */
    fun filesDirectory(context: Context): File = File(context.filesDir, FILES_DIR)

    /** 백업에서 뺀다(`backup_rules.xml`, `data_extraction_rules.xml`). */
    const val FILES_DIR = "share"
}

/** JWT 가운데 조각의 `sub`. 읽지 못하면 null. 서명은 서버가 본다(여기서는 계정 구분에만 쓴다). */
fun jwtSubject(token: String): String? = runCatching {
    val payload = token.split('.').getOrNull(1) ?: return null
    val json = String(Base64.getUrlDecoder().decode(payload.padEnd((payload.length + 3) / 4 * 4, '=')), Charsets.UTF_8)
    JSONObject(json).optString("sub").ifEmpty { null }
}.getOrNull()
