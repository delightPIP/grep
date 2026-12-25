package com.unwrap.grep.feature.share.adapter

import android.content.Context
import androidx.work.Data
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/** 올리다 세션이 사라져 보존한 공유 한 건. [input]은 작업 입력 그대로라 멱등키와 넣은 계정이 남는다. */
internal data class HeldShare(val workId: String, val input: Data)

/**
 * 세션이 사라진 뒤 남은 공유를 다시 로그인할 때까지 두는 곳(MOB-003 규칙 9).
 * WorkManager에 다시 시도로 두면 로그인을 기다리는 동안 시도 상한([MAX_ATTEMPTS])을 다 써서 작업에서 빼 여기에 둔다.
 */
object ShareHeldStore {
    /** 공유한 글과 주소가 들어 있어 백업에서 뺀다(`backup_rules.xml`, `data_extraction_rules.xml`). */
    const val PREFS_NAME = "grep.share.held"
    private const val KEY = "held"

    /** 보존한다. 파일은 캐시에 그대로 둔다. 기기에 쓰지 못하면 false. */
    @Synchronized
    internal fun hold(context: Context, workId: UUID, input: Data): Boolean =
        save(context, load(context) + HeldShare(workId.toString(), input))

    /**
     * 로그인한 계정이 넣은 것은 다시 대기열에 넣고, 다른 계정이 넣은 것은 파일과 함께 버린다(규칙 7).
     * 로그인 전이면 그대로 둔다. 앱이 터미널을 열 때(앱 시작, 로그인 직후) 부른다.
     */
    @Synchronized
    fun release(context: Context) {
        val current = ShareAccount.current(context) ?: return
        val held = load(context)
        if (held.isEmpty()) return
        val (mine, others) = splitHeldShares(held, current)
        // 넣고 나서 지운다. 사이에 앱이 죽어 두 번 넣어도 멱등키가 같다.
        mine.forEach { ShareQueue.enqueue(context, it.input) }
        others.forEach { ShareQueue.cachedFile(it.input)?.delete() }
        save(context, emptyList())
    }

    /** 공유 시트가 로그인 안 됨을 보였다. 저장하지 않은 것으로 끝낸다(규칙 1·2). */
    @Synchronized
    fun discard(context: Context, workId: UUID) {
        val (discarded, kept) = load(context).partition { it.workId == workId.toString() }
        if (discarded.isEmpty()) return
        discarded.forEach { ShareQueue.cachedFile(it.input)?.delete() }
        save(context, kept)
    }

    /** 로그아웃했다. 파일은 [ShareAccount.clearShares]가 폴더째 지운다. */
    @Synchronized
    fun clear(context: Context) {
        save(context, emptyList())
    }

    private fun load(context: Context): List<HeldShare> = decodeHeldShares(prefs(context).getString(KEY, null))

    // 작업이 끝나면 프로세스가 바로 죽을 수 있어 기다려 쓴다.
    private fun save(context: Context, held: List<HeldShare>): Boolean =
        prefs(context).edit().putString(KEY, encodeHeldShares(held)).commit()

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
}

/** 지금 계정이 넣은 것과 다른 계정이 넣은 것. */
internal fun splitHeldShares(held: List<HeldShare>, current: String): Pair<List<HeldShare>, List<HeldShare>> =
    held.partition { it.input.getString(ShareQueue.KEY_OWNER) == current }

internal fun encodeHeldShares(held: List<HeldShare>): String = JSONArray().apply {
    held.forEach { share ->
        val input = JSONObject()
        share.input.keyValueMap.forEach { (key, value) -> input.put(key, value) }
        put(JSONObject().put("workId", share.workId).put("input", input))
    }
}.toString()

/** 읽을 수 없는 값은 버린다. */
internal fun decodeHeldShares(json: String?): List<HeldShare> {
    val array = runCatching { JSONArray(json ?: return emptyList()) }.getOrNull() ?: return emptyList()
    return (0 until array.length()).mapNotNull { index ->
        val share = array.optJSONObject(index) ?: return@mapNotNull null
        val input = share.optJSONObject("input") ?: return@mapNotNull null
        HeldShare(share.optString("workId"), decodeInput(input))
    }
}

/** 작업 입력의 값은 글·참거짓·정수(파일 크기, Long)뿐이다. JSON은 Int와 Long을 가르지 않아 정수는 Long으로 되돌린다. */
private fun decodeInput(input: JSONObject): Data {
    val builder = Data.Builder()
    input.keys().forEach { key ->
        when (val value = input.get(key)) {
            is Boolean -> builder.putBoolean(key, value)
            is Number -> builder.putLong(key, value.toLong())
            else -> builder.putString(key, value.toString())
        }
    }
    return builder.build()
}
