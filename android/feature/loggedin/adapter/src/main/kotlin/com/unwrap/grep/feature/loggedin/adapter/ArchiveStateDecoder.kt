package com.unwrap.grep.feature.loggedin.adapter

import com.unwrap.grep.feature.loggedin.ui.ArchiveAutoGroupEntry
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveItemRow
import com.unwrap.grep.feature.loggedin.ui.ArchiveNamedCount
import com.unwrap.grep.feature.loggedin.ui.ArchiveSections
import com.unwrap.grep.core.withoutNulls
import com.unwrap.grep.generated.ArchiveViewState
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** core `ArchiveStatus`. */
enum class ArchiveLoadStatus { IDLE, LOADING, ERROR }

/** core `ArchiveState`를 읽은 값. 행의 고른 표시는 모델이 터미널 선택과 맞춰 붙인다. */
data class ArchiveStateValue(
    val rows: List<ArchiveItemRow>,
    val hasMore: Boolean,
    val status: ArchiveLoadStatus,
    val sections: ArchiveSections,
    val total: Int? = null,
    val pickError: String? = null,
)

/** 보관함 채널 화면의 상태. 처음 열기 전(상태나 `archive`가 없음)이면 null. */
fun decodeArchiveState(state: ArchiveViewState?): ArchiveStateValue? =
    state?.archive?.toJson()?.withoutNulls()?.let(::decodeArchiveState)

/**
 * core 화면 계약 JSON(`ArchiveState`, 생성 모델의 `toJson()`과 같은 모양)을 읽는다.
 * 처음 열기 전(`null`)이거나 읽을 수 없으면 null.
 */
fun decodeArchiveState(json: String): ArchiveStateValue? =
    runCatching { JSONObject(json) }.getOrNull()?.let(::decodeArchiveState)

private fun decodeArchiveState(root: JSONObject): ArchiveStateValue {
    return ArchiveStateValue(
        rows = root.optJSONArray("items").objects().map(::decodeArchiveRow),
        hasMore = root.optBoolean("hasMore"),
        status = when (root.optString("status")) {
            "loading" -> ArchiveLoadStatus.LOADING
            "error" -> ArchiveLoadStatus.ERROR
            else -> ArchiveLoadStatus.IDLE
        },
        sections = ArchiveSections(
            groups = root.optJSONArray("groups").objects().map {
                ArchiveAutoGroupEntry(it.optString("group"), it.optString("value"), it.optInt("count"))
            },
            bundles = root.optJSONArray("bundles").objects().map { ArchiveNamedCount(it.optString("name"), it.optInt("count")) },
            savedSearches = root.optJSONArray("savedSearches").objects().map {
                ArchiveNamedCount(it.optString("query"), it.optInt("count"))
            },
            filter = decodeFilter(root.optJSONObject("filter")),
            period = root.optNullableString("period")?.takeIf { it.isNotEmpty() },
        ),
        total = if (root.has("total") && !root.isNull("total")) root.optInt("total") else null,
        pickError = root.optNullableString("pickError")?.takeIf { it.isNotEmpty() },
    )
}

private fun decodeFilter(filter: JSONObject?): ArchiveFilterValue = when (filter?.optString("kind")) {
    "auto" -> ArchiveFilterValue.Auto(filter.optString("group"), filter.optString("value"))
    "bundle" -> ArchiveFilterValue.Bundle(filter.optString("name"))
    "savedSearch" -> ArchiveFilterValue.SavedSearch(filter.optString("query"))
    else -> ArchiveFilterValue.All
}

private const val LIST_TAG_LIMIT = 3
private const val TEXT_TITLE_LIMIT = 24
private val seoulZone: ZoneId = ZoneId.of("Asia/Seoul")
private val savedAtFormatter: DateTimeFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")

/**
 * 보관함 한 행의 글자. core `ItemRowText`(ARC-004·005, iOS와 같은 규칙)를 옮긴 것이다.
 * shortcut: 규칙이 core와 Kotlin 두 곳에 있다. core가 행 글자를 화면 계약 JSON에 싣게 되면 그 값을 읽는다.
 */
internal fun decodeArchiveRow(item: JSONObject): ArchiveItemRow {
    val number = item.optInt("number")
    val rawTitle = item.optString("title")
    val status = item.optString("status")
    val source = item.optNullableString("source")?.takeIf { it.isNotEmpty() }
    val savedAt = formatSavedAt(item.optString("savedAt"))
    val tags = item.optJSONArray("tags")
    return ArchiveItemRow(
        number = number,
        title = if (item.optString("kind") == "text") textTitle(rawTitle) else rawTitle,
        meta = listOfNotNull(source, savedAt.takeIf { it.isNotEmpty() }).joinToString(" · "),
        summary = rowSummary(number, status, item.optNullableString("listSummary"), item.optNullableString("partialNote")),
        summaryIsWarning = status == "blocked" || status == "failed",
        tags = if (tags == null) emptyList() else (0 until minOf(tags.length(), LIST_TAG_LIMIT)).map { tags.optString(it) },
        pickTag = archivePickTag(number, item.optString("kind"), source, rawTitle),
        previewUrl = item.optNullableString("previewUrl")?.takeIf { it.isNotEmpty() },
    )
}

private val FileExtension = Regex("""\.([A-Za-z0-9]+)$""")

/** 고른 것 줄의 `<종류 낱말> <번호>`. 터미널 선택 줄과 같은 규칙이다(모듈이 달라 따로 둔다, iOS와 같음). */
internal fun archivePickTag(number: Int, kind: String, source: String?, title: String): String {
    val word = when (kind) {
        "text" -> "글"
        "file", "image" -> (source ?: FileExtension.find(title)?.groupValues?.get(1))?.uppercase() ?: "파일"
        else -> source ?: "링크"
    }
    return "$word $number"
}

private fun rowSummary(number: Int, status: String, listSummary: String?, partialNote: String?): String? = when (status) {
    "received", "processing" -> "· 요약 생성 중"
    "blocked" -> "! 본문 못 가져옴 → 고치기 $number"
    "failed" -> "! 요약 못 만듦  제목·출처만 넘김"
    else -> when {
        listSummary == null -> null
        !partialNote.isNullOrEmpty() -> "$listSummary ($partialNote)"
        else -> listSummary
    }
}

private fun textTitle(raw: String): String = raw.lineSequence().first().takeCharacters(TEXT_TITLE_LIMIT).trimEnd()

/** 앞에서 [limit]글자(사용자가 보는 글자 하나, 이모지·결합 문자 포함)까지. core `Character` 단위와 같다. */
private fun String.takeCharacters(limit: Int): String {
    val boundaries = java.text.BreakIterator.getCharacterInstance().also { it.setText(this) }
    var end = 0
    repeat(limit) {
        val next = boundaries.next()
        if (next == java.text.BreakIterator.DONE) return this
        end = next
    }
    return substring(0, end)
}

private fun formatSavedAt(raw: String): String =
    runCatching { Instant.parse(raw).atZone(seoulZone).format(savedAtFormatter) }.getOrDefault(raw)

internal fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

internal fun JSONObject.optNullableString(name: String): String? =
    if (has(name) && !isNull(name)) optString(name) else null
