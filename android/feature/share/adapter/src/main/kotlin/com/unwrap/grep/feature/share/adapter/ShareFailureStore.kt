package com.unwrap.grep.feature.share.adapter

import android.content.Context
import com.unwrap.grep.feature.share.ui.ShareFailure
import org.json.JSONArray
import org.json.JSONObject

/** 끝내 실패한 공유 한 건. 다음에 앱을 열 때 터미널 첫 줄에 알린다(MOB-003 규칙 6, U3-C-02). */
data class RememberedShareFailure(
    val label: String,
    val failure: ShareFailure,
    val ownerSubject: String? = null,
)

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

    /** 남은 실패를 모두 꺼내고 지운다. [currentSubject]가 주어지면 다른 계정(ownerSubject 불일치)의 알림은 걸러 낸다(U3-C-02). */
    @Synchronized
    fun take(context: Context, currentSubject: String? = null): List<RememberedShareFailure> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val list = decodeFailures(prefs.getString(KEY, null))
        if (list.isNotEmpty()) prefs.edit().remove(KEY).apply()
        if (currentSubject == null) return list
        return list.filter { it.ownerSubject == null || it.ownerSubject == currentSubject }
    }

    @Synchronized
    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }
}

/**
 * 남은 실패를 꺼내 core 화면 계약 JSON(`ShareFailureNotice`)으로 바꾼다. core가 터미널을 열 때 `shareFailed` 줄로 알린다.
 * core `SaveFailure`에 없는 이유(로그인 없음·파일 못 읽음)는 `serverError`로 보낸다.
 */
fun ShareFailureStore.takeAsViewJson(context: Context, currentSubject: String? = null): String =
    shareFailuresViewJson(take(context, currentSubject))

internal fun shareFailuresViewJson(list: List<RememberedShareFailure>): String = JSONArray().apply {
    list.forEach { item ->
        val failure = item.failure
        val reason = JSONObject()
        when (failure.reason) {
            "disconnected", "timedOut", "serverError" -> reason.put("kind", failure.reason)
            "unsupportedFormat" -> reason.put("kind", "unsupportedFormat").put("fileExtension", failure.fileExtension.orEmpty())
            "tooLarge" -> reason.put("kind", "tooLarge").put("fileName", failure.fileName ?: item.label).put("bytes", failure.bytes ?: 0L)
            "textTooLarge" -> reason.put("kind", "textTooLarge").put("bytes", failure.bytes ?: 0L)
                .put("limitMegabytes", TEXT_LIMIT_MEGABYTES)
            else -> reason.put("kind", "serverError")
        }
        put(JSONObject().put("name", item.label).put("reason", reason))
    }
}.toString()

internal fun encodeFailures(list: List<RememberedShareFailure>): String = JSONArray().apply {
    list.forEach { item ->
        put(
            JSONObject()
                .put("label", item.label)
                .put("reason", item.failure.reason)
                .putOpt("fileName", item.failure.fileName)
                .putOpt("bytes", item.failure.bytes)
                .putOpt("fileExtension", item.failure.fileExtension)
                .putOpt("ownerSubject", item.ownerSubject),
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
            ownerSubject = item.optString("ownerSubject").ifEmpty { null },
        )
    }
}

/** COM-005 값: 글 본문 크기 상한(core `ContentLimits.textMegabytes`와 같은 값). */
private const val TEXT_LIMIT_MEGABYTES = 2
