package com.unwrap.grep.feature.share.adapter

import com.unwrap.grep.feature.share.ui.ShareFailure
import org.json.JSONObject

/** Swift `ShareSaveEncoder` 결과. 받는 화면이 M4 문구를 고르는 데 쓴다. */
sealed interface ShareSaveResult {
    /** 서버가 자료를 가졌다(새로 저장, 이미 있음, 휴지통에 있음). */
    data class Stored(
        val kind: StoredKind,
        val number: Int,
        val title: String,
        val itemKind: String,
        val status: String,
    ) : ShareSaveResult

    /** 이 기기에 로그인 세션이 없다. 공유할 때는 앱 로그인으로 안내하고, 뒤에서 올리다 만나면 보존한다. */
    data object NotSignedIn : ShareSaveResult

    /** 세션이 끝났다. 앱에서 다시 로그인해야 한다. */
    data object SessionExpired : ShareSaveResult

    /** 넣은 뒤 다른 계정으로 바뀌었다. 저장하지 않고 조용히 버린다(MOB-003 규칙 7). */
    data object AccountChanged : ShareSaveResult

    /** 연결 끊김·응답 없음·서버 오류. 망이 붙은 뒤 다시 올린다. */
    data class Retry(val failure: ShareFailure) : ShareSaveResult

    /** 다시 올려도 같은 실패(받지 않는 형식, 크기 넘음). */
    data class Failed(val failure: ShareFailure) : ShareSaveResult

    data object Cancelled : ShareSaveResult
}

enum class StoredKind { SAVED, DUPLICATE, IN_TRASH }

/** 읽을 수 없는 JSON은 서버 오류로 보고 다시 시도한다. */
fun decodeShareSaveResult(json: String): ShareSaveResult {
    val root = runCatching { JSONObject(json) }.getOrNull() ?: return ShareSaveResult.Retry(ShareFailure(SERVER_ERROR))
    val failure = ShareFailure(
        reason = root.optString("reason").ifEmpty { SERVER_ERROR },
        fileName = root.optString("fileName").ifEmpty { null },
        bytes = if (root.has("bytes")) root.optLong("bytes") else null,
        fileExtension = root.optString("fileExtension").ifEmpty { null },
    )
    return when (root.optString("result")) {
        "saved" -> stored(StoredKind.SAVED, root)
        "duplicate" -> stored(StoredKind.DUPLICATE, root)
        "inTrash" -> stored(StoredKind.IN_TRASH, root)
        "notSignedIn" -> ShareSaveResult.NotSignedIn
        "sessionExpired" -> ShareSaveResult.SessionExpired
        "failed" -> ShareSaveResult.Failed(failure)
        "cancelled" -> ShareSaveResult.Cancelled
        else -> ShareSaveResult.Retry(failure)
    }
}

private fun stored(kind: StoredKind, root: JSONObject) = ShareSaveResult.Stored(
    kind = kind,
    number = root.optInt("number"),
    title = root.optString("title"),
    itemKind = root.optString("kind"),
    status = root.optString("status"),
)

internal const val SERVER_ERROR = "serverError"

/** 대기열이 이 결과를 어떻게 다룰지. [HOLD]는 다시 로그인할 때까지 보존한다(MOB-003 규칙 9). */
enum class ShareWorkDecision { SUCCESS, RETRY, HOLD, FAILURE }

/**
 * 올리기 전에 넣은 계정([owner])과 지금 계정([current])을 견준다. 같으면 null(올린다).
 * 세션이 사라진 것은 계정이 바뀐 것과 다르다. 앞은 보존하고(MOB-003 규칙 9) 뒤는 버린다(규칙 7).
 */
fun shareOwnerMismatch(owner: String?, current: String?): ShareSaveResult? = when {
    // 누구 것인지 모르는 옛 작업은 지금 계정에 저장하지 않는다.
    owner == null -> ShareSaveResult.AccountChanged
    current == null -> ShareSaveResult.NotSignedIn
    current != owner -> ShareSaveResult.AccountChanged
    else -> null
}

/**
 * 결과마다 대기열의 다음 걸음. 망 문제·취소는 [MAX_ATTEMPTS]번까지 다시 올리고(WorkManager가 망이 붙을 때까지 기다린다),
 * 세션이 없으면 보존하고, 계정이 바뀌었거나 형식·크기 실패는 다시 올려도 같아서 멈춘다.
 */
fun shareWorkDecision(result: ShareSaveResult, attempt: Int): ShareWorkDecision = when (result) {
    is ShareSaveResult.Stored -> ShareWorkDecision.SUCCESS
    is ShareSaveResult.Retry, ShareSaveResult.Cancelled ->
        if (attempt + 1 < MAX_ATTEMPTS) ShareWorkDecision.RETRY else ShareWorkDecision.FAILURE
    ShareSaveResult.NotSignedIn, ShareSaveResult.SessionExpired -> ShareWorkDecision.HOLD
    ShareSaveResult.AccountChanged, is ShareSaveResult.Failed -> ShareWorkDecision.FAILURE
}

/**
 * 끝내 실패해 다음에 앱을 열 때 알릴 실패(MOB-003 규칙 6). 계정이 바뀐 작업은 알리지 않는다(규칙 7, 앞 계정 자료다).
 * 로그인 없음·세션 만료는 보존했다가 다시 올리므로 실패가 아니다(규칙 9).
 */
fun shareFailureToRemember(result: ShareSaveResult): ShareFailure? = when (result) {
    is ShareSaveResult.Failed -> result.failure
    is ShareSaveResult.Retry -> result.failure
    ShareSaveResult.Cancelled -> ShareFailure(SERVER_ERROR)
    ShareSaveResult.NotSignedIn, ShareSaveResult.SessionExpired, ShareSaveResult.AccountChanged, is ShareSaveResult.Stored -> null
}

/**
 * 한 건을 올리는 최대 횟수(MOB-003 값). core `ShareQueueRules.maxAttempts`와 같은 값이다(#336).
 * 망이 붙지 않으면 WorkManager는 이 횟수를 쓰지 않고 기다린다.
 */
const val MAX_ATTEMPTS = 5
