package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalFormat
import com.unwrap.grep.feature.terminal.ui.TerminalItemRefUi
import com.unwrap.grep.feature.terminal.ui.TerminalItemRowUi
import org.json.JSONArray
import org.json.JSONObject

internal fun decodeItemRefs(array: JSONArray?): List<TerminalItemRefUi> {
    if (array == null) return emptyList()
    return (0 until array.length()).mapNotNull { i ->
        val obj = array.optJSONObject(i) ?: return@mapNotNull null
        val number = obj.optInt("number")
        val title = obj.optString("title", "")
        TerminalItemRefUi(number = number, title = title, tag = pickTag(number, obj.optString("kind"), obj.optNullableString("source"), title))
    }
}

internal fun decodeItemRows(array: JSONArray?, pickedNumbers: Set<Int>): List<TerminalItemRowUi> {
    if (array == null) return emptyList()
    return (0 until array.length()).mapNotNull { i ->
        val obj = array.optJSONObject(i) ?: return@mapNotNull null
        decodeItemRow(obj, pickedNumbers)
    }
}

internal fun decodeItemRow(obj: JSONObject, pickedNumbers: Set<Int>): TerminalItemRowUi {
    val number = obj.optInt("number")
    val kind = obj.optString("kind")
    val rawTitle = obj.optString("title", "")
    val title = if (kind == "text") TerminalFormat.formatTextTitle(rawTitle) else rawTitle
    val source = obj.optString("source").takeIf { obj.has("source") && !obj.isNull("source") && it.isNotEmpty() }
    val savedAt = TerminalFormat.formatSavedAt(obj.optString("savedAt", ""))
    val meta = listOfNotNull(source, savedAt.takeIf { it.isNotEmpty() }).joinToString(" · ")
    val status = obj.optString("status")
    val listSummary = obj.optString("listSummary").takeIf { obj.has("listSummary") && !obj.isNull("listSummary") && it.isNotEmpty() }
    val partialNote = obj.optString("partialNote").takeIf { obj.has("partialNote") && !obj.isNull("partialNote") && it.isNotEmpty() }

    val (summary, summaryIsWarning) = when (status) {
        "received", "processing" -> "· 요약 생성 중" to false
        "blocked" -> "! 본문 못 가져옴 → 고치기 $number" to true
        "failed" -> "! 요약 못 만듦  제목·출처만 넘김" to true
        else -> {
            val combined = when {
                listSummary != null && partialNote != null -> "$listSummary ($partialNote)"
                listSummary != null -> listSummary
                else -> null
            }
            combined to false
        }
    }

    val matchedIn = obj.optString("matchedIn").takeIf { obj.has("matchedIn") && !obj.isNull("matchedIn") }
    val matchLabel = if (matchedIn == "imageText") "이미지 속 글자" else null
    val tagsArray = obj.optJSONArray("tags") ?: JSONArray()
    val tags = (0 until minOf(tagsArray.length(), 3)).map { tagsArray.optString(it) }.filter { it.isNotEmpty() }

    return TerminalItemRowUi(
        number = number,
        title = title,
        meta = meta,
        summary = summary,
        summaryIsWarning = summaryIsWarning,
        matchLabel = matchLabel,
        tags = tags,
        isPicked = number in pickedNumbers,
    )
}

private val FileExtension = Regex("""\.([A-Za-z0-9]+)$""")

/**
 * 선택 칩·선택 줄의 `<종류 낱말> <번호>`(ARC-003 규칙 14, 웹 `pickWord`·iOS `PickWord`와 같다).
 * 링크는 호스트, 글은 `글`, 파일은 확장자 대문자(이미지도 `PNG` 등).
 * shortcut: 호스트가 없는 링크·형식이 없는 파일은 정책에 낱말이 없어 `링크`·`파일`로 둔다(웹과 같음).
 */
internal fun pickTag(number: Int, kind: String, source: String?, title: String): String {
    val word = when (kind) {
        "text" -> "글"
        "file", "image" -> (source?.takeIf { it.isNotEmpty() } ?: FileExtension.find(title)?.groupValues?.get(1))?.uppercase() ?: "파일"
        else -> source?.takeIf { it.isNotEmpty() } ?: "링크"
    }
    return "$word $number"
}
