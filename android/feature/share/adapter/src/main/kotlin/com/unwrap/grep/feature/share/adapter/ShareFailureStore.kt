package com.unwrap.grep.feature.share.adapter

import android.content.Context
import com.unwrap.grep.feature.share.ui.ShareFailure
import com.unwrap.grep.feature.share.ui.shareFailureText
import org.json.JSONArray
import org.json.JSONObject

/** 끝내 실패한 공유 한 건. 다음에 앱을 열 때 터미널 첫 줄에 알린다(MOB-003 규칙 6). */
data class RememberedShareFailure(val label: String, val failure: ShareFailure)

/**
 * 공유 시트가 이미 닫혔어도 실패 알림을 잃지 않도록 기기에 남겨 둔다. 앱이 열리면 한 번 읽고 지운다.
 */
object ShareFailureStore {
    private const val PREFS = "grep.share.failures"
    private const val KEY = "failures"

    @Synchronized
    fun record(context: Context, failure: RememberedShareFailure) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val list = decodeFailures(prefs.getString(KEY, null)) + failure
        prefs.edit().putString(KEY, encodeFailures(list)).apply()
    }

    /** 남은 실패를 모두 꺼내고 지운다. */
    @Synchronized
    fun take(context: Context): List<RememberedShareFailure> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val list = decodeFailures(prefs.getString(KEY, null))
        if (list.isNotEmpty()) prefs.edit().remove(KEY).apply()
        return list
    }

    @Synchronized
    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }
}

/** 터미널 첫 줄 문구. 공유 시트와 같은 실패 문구를 쓴다. */
fun shareFailureNotice(failure: RememberedShareFailure): String =
    if (failure.failure.reason == NOT_SIGNED_IN) {
        "공유로 저장 안 됨: 로그인 안 됨  ${failure.label}"
    } else {
        "공유로 저장 안 됨: ${shareFailureText(failure.failure)}  ${failure.label}"
    }

internal fun encodeFailures(list: List<RememberedShareFailure>): String = JSONArray().apply {
    list.forEach { item ->
        put(
            JSONObject()
                .put("label", item.label)
                .put("reason", item.failure.reason)
                .putOpt("fileName", item.failure.fileName)
                .putOpt("bytes", item.failure.bytes)
                .putOpt("fileExtension", item.failure.fileExtension),
        )
    }
}.toString()

internal fun decodeFailures(json: String?): List<RememberedShareFailure> {
    val array = runCatching { JSONArray(json ?: return emptyList()) }.getOrNull() ?: return emptyList()
    return (0 until array.length()).mapNotNull { index ->
        val item = array.optJSONObject(index) ?: return@mapNotNull null
        RememberedShareFailure(
            label = item.optString("label"),
            failure = ShareFailure(
                reason = item.optString("reason").ifEmpty { SERVER_ERROR },
                fileName = item.optString("fileName").ifEmpty { null },
                bytes = if (item.has("bytes")) item.optLong("bytes") else null,
                fileExtension = item.optString("fileExtension").ifEmpty { null },
            ),
        )
    }
}
