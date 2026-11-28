package com.unwrap.grep.feature.share.adapter

import org.json.JSONObject

/** Swift `ShareSaveEncoder` 결과. 받는 화면(#227)이 M4 문구를 고르는 데 쓴다. */
sealed interface ShareSaveResult {
    /** 서버가 자료를 가졌다(새로 저장, 이미 있음, 휴지통에 있음). */
    data class Stored(
        val kind: StoredKind,
        val number: Int,
        val title: String,
        val itemKind: String,
        val status: String,
    ) : ShareSaveResult

    /** 앱에 로그인하지 않았다. 저장하지 않고 앱 로그인으로 안내한다. */
    data object NotSignedIn : ShareSaveResult

    /** 세션이 끝났다. 앱에서 다시 로그인해야 한다. */
    data object SessionExpired : ShareSaveResult

    /** 연결 끊김·응답 없음·서버 오류. 망이 붙은 뒤 다시 올린다. */
    data class Retry(val reason: String) : ShareSaveResult

    /** 다시 올려도 같은 실패(받지 않는 형식, 크기 넘음). */
    data class Failed(val reason: String) : ShareSaveResult

    data object Cancelled : ShareSaveResult
}

enum class StoredKind { SAVED, DUPLICATE, IN_TRASH }

/** 읽을 수 없는 JSON은 서버 오류로 보고 다시 시도한다. */
fun decodeShareSaveResult(json: String): ShareSaveResult {
    val root = runCatching { JSONObject(json) }.getOrNull() ?: return ShareSaveResult.Retry(SERVER_ERROR)
    val reason = root.optString("reason").ifEmpty { SERVER_ERROR }
    return when (root.optString("result")) {
        "saved" -> stored(StoredKind.SAVED, root)
        "duplicate" -> stored(StoredKind.DUPLICATE, root)
        "inTrash" -> stored(StoredKind.IN_TRASH, root)
        "notSignedIn" -> ShareSaveResult.NotSignedIn
        "sessionExpired" -> ShareSaveResult.SessionExpired
        "failed" -> ShareSaveResult.Failed(reason)
        "cancelled" -> ShareSaveResult.Cancelled
        else -> ShareSaveResult.Retry(reason)
    }
}

private fun stored(kind: StoredKind, root: JSONObject) = ShareSaveResult.Stored(
    kind = kind,
    number = root.optInt("number"),
    title = root.optString("title"),
    itemKind = root.optString("kind"),
    status = root.optString("status"),
)

private const val SERVER_ERROR = "serverError"

/** 대기열이 이 결과를 어떻게 다룰지. */
enum class ShareWorkDecision { SUCCESS, RETRY, FAILURE }

/**
 * 결과마다 대기열의 다음 걸음. 망 문제·취소는 [MAX_ATTEMPTS]번까지 다시 올리고(WorkManager가 망이 붙을 때까지 기다린다),
 * 로그인이 없거나 형식·크기 실패는 다시 올려도 같아서 멈춘다.
 */
fun shareWorkDecision(result: ShareSaveResult, attempt: Int): ShareWorkDecision = when (result) {
    is ShareSaveResult.Stored -> ShareWorkDecision.SUCCESS
    is ShareSaveResult.Retry, ShareSaveResult.Cancelled ->
        if (attempt + 1 < MAX_ATTEMPTS) ShareWorkDecision.RETRY else ShareWorkDecision.FAILURE
    ShareSaveResult.NotSignedIn, ShareSaveResult.SessionExpired, is ShareSaveResult.Failed -> ShareWorkDecision.FAILURE
}

/** 한 건을 올리는 최대 횟수. 망이 붙지 않으면 WorkManager는 이 횟수를 쓰지 않고 기다린다. */
const val MAX_ATTEMPTS = 8
