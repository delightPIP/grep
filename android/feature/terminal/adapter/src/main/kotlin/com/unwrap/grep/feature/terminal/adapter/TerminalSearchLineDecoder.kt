package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalChipUi
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.ChipLine
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi.TextLine
import com.unwrap.grep.feature.terminal.ui.TerminalTone
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId

// 찾기·최근·0건·없는 명령 줄(#218). 문구는 웹 `lines/search.tsx`·`lines/guide.tsx`·`format/title.ts`와 같다.

/** core `Period`(commands 3절 시점). `from`·`to`는 반열린 구간이다. */
internal data class TerminalPeriod(val label: String, val from: String, val to: String) {
    /** `10/1~10/31`. 한국 날짜이고 `to`는 1ms 앞이 마지막 날이다(웹 `periodDays`). */
    val range: String?
        get() = runCatching {
            val first = Instant.parse(from).atZone(seoulZone).toLocalDate()
            val last = Instant.parse(to).minusMillis(1).atZone(seoulZone).toLocalDate()
            "${first.monthValue}/${first.dayOfMonth}~${last.monthValue}/${last.dayOfMonth}"
        }.getOrNull()
}

private val seoulZone: ZoneId = ZoneId.of("Asia/Seoul")

internal fun JSONObject.optPeriod(): TerminalPeriod? {
    val period = optJSONObject("period") ?: return null
    return TerminalPeriod(period.optString("label"), period.optString("from"), period.optString("to"))
}

/** 찾기 머리줄 `4건`·`23건 중 10건`, 시점이 붙으면 ` · 지난달 (10/1~10/31)`(웹 `listHeader`). */
internal fun listHeader(total: Int, shown: Int, period: TerminalPeriod?): String {
    val count = if (shown < total) "${total}건 중 ${shown}건" else "${total}건"
    if (period == null) return count
    val range = period.range?.let { " ($it)" }.orEmpty()
    return "$count · ${period.label}$range"
}

/**
 * commands 5절 없는 명령. 가까운 명령(#118)이 있으면 `→ <제안>?`를 더한다. 제안 칩은 입력줄에 찍기만 하고,
 * 엔터 한 번으로 실행하는 것은 core가 맡는다.
 * shortcut: 제안이 없을 때 웹의 `→ 명령 목록: 도움말` 줄은 아직 없다. #218 범위 밖이라 뒤 작업에서 더한다.
 */
internal fun unknownCommandEntries(line: JSONObject): List<TerminalEntryUi> {
    val error = TextLine(TerminalTone.ERROR, "✗", "없는 명령:", " ${line.optString("name", "")}")
    val suggestion = line.optNullableString("suggestion")?.takeIf { it.isNotBlank() } ?: return listOf(error)
    return listOf(
        error,
        ChipLine(prefix = "→ ", chips = listOf(TerminalChipUi(suggestion, suggestion, stagesOnly = true)), suffix = "?"),
    )
}

/** 시점이 없는 `최근`은 머리 없이 목록만, 시점이 있으면 찾기와 같은 머리(commands 6절). */
internal fun recentListEntries(line: JSONObject, pickedNumbers: Set<Int>): List<TerminalEntryUi> {
    val items = decodeItemRows(line.optJSONArray("items"), pickedNumbers)
    val period = line.optPeriod()
    val header = period?.let { listHeader(line.optNullableInt("total") ?: items.size, items.size, it) }
    return listOf(TerminalEntryUi.ItemList(header = header, items = items, hasMore = line.optBoolean("hasMore", false)))
}

/**
 * 찾기 결과. ARC-012 규칙 9: 이미 찾아둔 검색어(`isSavedSearch`, 같은 블록의 찾아두기 결과)와
 * 시점이 붙은 찾기에는 `→ 찾아두기 <검색어>` 칩을 두지 않는다(웹 `saveQueryFor`).
 */
internal fun searchResultEntries(line: JSONObject, pickedNumbers: Set<Int>, savedInBlock: Boolean): List<TerminalEntryUi> {
    val items = decodeItemRows(line.optJSONArray("items"), pickedNumbers)
    val period = line.optPeriod()
    val list = TerminalEntryUi.ItemList(
        header = listHeader(line.optInt("total", 0), items.size, period),
        items = items,
        hasMore = line.optBoolean("hasMore", false),
    )
    val isSaved = line.has("isSavedSearch") && !line.isNull("isSavedSearch") && line.optBoolean("isSavedSearch")
    val query = line.optJSONObject("query")?.optString("text").orEmpty()
    if (isSaved || savedInBlock || period != null || query.isEmpty()) return listOf(list)
    return listOf(list, ChipLine(prefix = "→ ", chips = listOf(chip("찾아두기 $query"))))
}

/**
 * 0건. 뜻이 가까운 자료(#128)가 있으면 최근 저장 대신 그것을 보인다.
 * 시점이 붙으면 `0건: "결제" (지난달)` 뒤에 `→ 기간 없이: 찾기 결제`(commands 6절).
 */
internal fun noResultsEntries(line: JSONObject, pickedNumbers: Set<Int>): List<TerminalEntryUi> {
    val query = line.optJSONObject("query")
    val period = line.optPeriod()
    val related = decodeItemRows(line.optJSONArray("related"), pickedNumbers)
    val recent = decodeItemRows(line.optJSONArray("recent"), pickedNumbers)
    return buildList {
        if (period == null) {
            add(TextLine(TerminalTone.MUTED, "·", "0건: \"${query?.optString("text").orEmpty()}\""))
        } else {
            val bare = queryWithoutPeriod(query)
            add(TextLine(TerminalTone.MUTED, "·", "0건: \"$bare\" (${period.label})"))
            add(ChipLine(prefix = "→ 기간 없이: ", chips = listOf(chip("찾기 $bare"))))
        }
        if (related.isNotEmpty()) {
            add(TextLine(TerminalTone.MUTED, "·", "뜻이 가까운 자료 ${related.size}건 (낱말은 다름)"))
            add(TerminalEntryUi.ItemList(header = null, items = related, hasMore = false))
        } else if (recent.isNotEmpty()) {
            add(TextLine(TerminalTone.MUTED, "·", "최근 저장 ${recent.size}건 (검색 결과 아님)"))
            add(TerminalEntryUi.ItemList(header = null, items = recent, hasMore = false))
        }
    }
}

/** 시점 낱말을 뺀 검색어(`결제 #위젯`). 시점이 붙은 찾기의 `text`는 시점까지 친 그대로라 다시 만든다. */
private fun queryWithoutPeriod(query: JSONObject?): String {
    if (query == null) return ""
    val tags = query.stringList("tags").map { "#$it" }
    return (listOf(query.optString("words")) + tags).filter { it.isNotEmpty() }.joinToString(" ")
}
