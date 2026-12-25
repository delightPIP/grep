package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.sp
import java.time.LocalDate

/** ARC-007 값의 낱말. 형식·날짜는 정책 값 그대로, 출처의 `direct`는 "직접 넣음"(웹 `archive.tsx`와 같다). */
private val FormatLabel = mapOf("link" to "링크", "text" to "글", "image" to "이미지", "file" to "파일")
private val DateLabel = mapOf("today" to "오늘", "week" to "이번 주", "month" to "이번 달", "earlier" to "그 전")

/** 태그 묶음 이름표는 ARC-004 `태그 (AI 추정)`. */
private val GroupTitle = mapOf("format" to "형식", "source" to "출처", "date" to "날짜", "tag" to "태그 (AI 추정)")
private val GroupOrder = listOf("format", "source", "date", "tag")

/** 자동 묶음 값의 표시 낱말. */
internal fun autoGroupLabel(group: String, value: String): String = when (group) {
    "format" -> FormatLabel[value] ?: value
    "date" -> DateLabel[value] ?: value
    "source" -> if (value == "direct") "직접 넣음" else value
    else -> "#$value"
}

/** 목록 머리 이름. shortcut: `전체`는 정책에 문구가 없어 웹과 같은 AI 제안이다. PO 확인 때 바꾼다. */
internal fun archiveFilterTitle(filter: ArchiveFilterValue): String = when (filter) {
    ArchiveFilterValue.All -> "전체"
    is ArchiveFilterValue.Auto -> "${GroupTitle[filter.group] ?: filter.group} · ${autoGroupLabel(filter.group, filter.value)}"
    is ArchiveFilterValue.Bundle -> "묶음 ${filter.name}"
    is ArchiveFilterValue.SavedSearch -> "찾기 ${filter.query}"
}

/** 구역 한 칸: 이름, 건수(전체는 없음), 누르면 걸 거르기. */
internal data class ArchiveSectionEntry(val label: String, val count: Int?, val filter: ArchiveFilterValue)

/** 구역 한 무리: 무리 이름(전체는 없음)과 칸들. */
internal data class ArchiveSectionGroup(val title: String?, val entries: List<ArchiveSectionEntry>)

/**
 * ARC-007 차례(전체 → 묶음 → 저장한 찾기 → 형식·출처·날짜·태그)로 무리를 만든다.
 * 묶음은 0건도 보이고(ARC-003 규칙 18), 0건 저장한 찾기와 0건 자동 묶음은 뺀다(ARC-012). 칸이 없는 무리는 뺀다.
 */
internal fun archiveSectionGroups(sections: ArchiveSections): List<ArchiveSectionGroup> = buildList {
    add(ArchiveSectionGroup(null, listOf(ArchiveSectionEntry("전체", null, ArchiveFilterValue.All))))
    sections.bundles.map { ArchiveSectionEntry(it.name, it.count, ArchiveFilterValue.Bundle(it.name)) }
        .takeIf { it.isNotEmpty() }?.let { add(ArchiveSectionGroup("묶음", it)) }
    sections.savedSearches.filter { it.count > 0 }
        .map { ArchiveSectionEntry(it.name, it.count, ArchiveFilterValue.SavedSearch(it.name)) }
        .takeIf { it.isNotEmpty() }?.let { add(ArchiveSectionGroup("저장한 찾기", it)) }
    GroupOrder.forEach { group ->
        sections.groups.filter { it.group == group && it.count > 0 }
            .map { ArchiveSectionEntry(autoGroupLabel(group, it.value), it.count, ArchiveFilterValue.Auto(group, it.value)) }
            .takeIf { it.isNotEmpty() }?.let { add(ArchiveSectionGroup(GroupTitle.getValue(group), it)) }
    }
}

/**
 * 보관함 날짜 낱말(ARC-007 규칙 12). 터미널 `찾기`·`최근`의 시점(F22)과 같은 말이고 core가 같은 해석기로 구간을 만든다.
 * 지난달보다 오래된 것은 그 앞 두 달을 `N월`로 보인다(웹 `periodChoices`와 같다).
 */
internal fun archivePeriodChoices(today: LocalDate = LocalDate.now()): List<String> =
    listOf("오늘", "어제", "이번주", "지난주", "이번달", "지난달") +
        listOf(2L, 3L).map { "${today.minusMonths(it).monthValue}월" }

/** 목록 머리 이름. 날짜가 걸려 있으면 뒤에 붙이고, 전체에 걸린 날짜는 날짜만 쓴다(웹 `archiveTitle`). */
internal fun archiveTitle(filter: ArchiveFilterValue, period: String?): String = when {
    period == null -> archiveFilterTitle(filter)
    filter == ArchiveFilterValue.All -> period
    else -> "${archiveFilterTitle(filter)} · $period"
}

/** 날짜를 겹쳐 걸 수 있는 조건. 묶음·저장한 찾기는 core가 날짜를 고르면 전체로 바꾸고, 날짜 묶음은 이미 날짜다. */
internal fun canAddArchivePeriod(filter: ArchiveFilterValue): Boolean =
    filter == ArchiveFilterValue.All || (filter is ArchiveFilterValue.Auto && filter.group != "date")

/** 첫 화면인가. 아무 조건도, 날짜도 걸리지 않았을 때다. */
internal fun isArchiveHome(sections: ArchiveSections): Boolean =
    sections.filter == ArchiveFilterValue.All && sections.period == null

/** 걸린 조건의 건수. 서버 묶음 건수로 알 수 있을 때만이고, 날짜가 겹치면 모른다. */
internal fun knownArchiveCount(sections: ArchiveSections): Int? {
    if (sections.period != null) return null
    return when (val filter = sections.filter) {
        ArchiveFilterValue.All -> null
        is ArchiveFilterValue.Auto -> sections.groups.firstOrNull { it.group == filter.group && it.value == filter.value }?.count
        is ArchiveFilterValue.Bundle -> sections.bundles.firstOrNull { it.name == filter.name }?.count
        is ArchiveFilterValue.SavedSearch -> savedSearchOf(sections, filter.query)?.count
    }
}

/**
 * 보관함 첫 화면 머리(ARC-007 규칙 13, 웹 `ArchiveHome`). 찾기 칸, 구역 버튼(묶음 → 저장한 찾기 → 형식·출처·날짜·태그),
 * `휴지통`, 그 아래 목록 이름 `전체`. 찾기 칸은 엔터로 그 낱말의 `찾기` 결과를 띄운다.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun ArchiveHomeHead(
    sections: ArchiveSections,
    onSelect: (ArchiveFilterValue) -> Unit,
    /** 찾기 칸에 검색어를 넣었다. */
    onSearch: (String) -> Unit,
    onRun: (String) -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxWidth().testTag("archiveSections"),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        ArchiveSearchBox(onSearch = onSearch)
        // 전체는 첫 화면 자체라 버튼으로 두지 않는다.
        archiveSectionGroups(sections).filter { it.title != null }.forEach { group ->
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                MonoText(text = group.title.orEmpty(), color = LoggedInPalette.InkMuted, size = 12)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    group.entries.forEach { entry -> SectionChip(entry = entry, isCurrent = false, onSelect = onSelect) }
                }
            }
        }
        // shortcut: 휴지통 건수는 보관함 상태에 없어 이름만 보인다(웹과 같다). 건수가 계약에 생기면 붙인다.
        SectionChip(
            entry = ArchiveSectionEntry(TRASH_COMMAND, null, ArchiveFilterValue.All),
            isCurrent = false,
            onSelect = { onRun(TRASH_COMMAND) },
            testTag = "archiveTrashButton",
        )
        MonoText(
            text = archiveFilterTitle(ArchiveFilterValue.All),
            color = LoggedInPalette.Ink,
            bold = true,
            size = 13,
            modifier = Modifier.padding(top = 4.dp).testTag("archiveFilterTitle"),
        )
    }
}

/**
 * 들어간 화면 머리(ARC-007 규칙 13, 웹 `ArchiveEnteredHead`): `‹ 보관함 / <조건> N건`, 그 아래 날짜 더하기 칩 줄(규칙 12).
 * 날짜 칩은 건수로 고르는 묶음이 아니라 걸린 조건에 덧붙이는 범위라 건수 없이 가로로 넘긴다. 걸린 날짜를 다시 누르면 푼다.
 * 찾기 결과면 줄 끝에 `이 찾기 저장`·`저장한 찾기`·`지우기` 가운데 하나를 둔다(ARC-012 규칙 10·11).
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun ArchiveEnteredHead(
    sections: ArchiveSections,
    typedQuery: String?,
    onGoHome: () -> Unit,
    onPeriod: (String?) -> Unit,
    onRun: (String) -> Unit,
) {
    Column(modifier = Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        // 검색어가 길거나 글자가 커서 한 줄에 다 못 들어가면 저장한 찾기 칸을 아랫줄로 내린다(iOS와 같다).
        FlowRow(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Row(
                modifier = Modifier.padding(end = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                SectionChip(
                    entry = ArchiveSectionEntry("‹ 보관함", null, ArchiveFilterValue.All),
                    isCurrent = false,
                    onSelect = { onGoHome() },
                    testTag = "archiveBackButton",
                    spokenLabel = "보관함으로 돌아가기",
                )
                MonoText(text = "/", color = LoggedInPalette.InkMuted, size = 13)
                MonoText(
                    text = archiveTitle(sections.filter, sections.period),
                    color = LoggedInPalette.Ink,
                    bold = true,
                    size = 13,
                    modifier = Modifier.weight(1f, fill = false).testTag("archiveFilterTitle"),
                )
                knownArchiveCount(sections)?.let { MonoText(text = "${it}건", color = LoggedInPalette.InkMuted, size = 12) }
            }
            savedSearchControl(sections, typedQuery)?.let { SavedSearchControlView(it, onRun) }
        }
        if (canAddArchivePeriod(sections.filter)) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
                    .testTag("archivePeriodRow"),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                MonoText(text = "날짜 더하기", color = LoggedInPalette.InkMuted, size = 12)
                archivePeriodChoices().forEach { label ->
                    val isCurrent = sections.period == label
                    SectionChip(
                        entry = ArchiveSectionEntry(if (isCurrent) "$label ✕" else label, null, ArchiveFilterValue.All),
                        isCurrent = isCurrent,
                        onSelect = { onPeriod(if (isCurrent) null else label) },
                        spokenLabel = if (isCurrent) "$label 풀기" else label,
                    )
                }
            }
        }
    }
}

@Composable
private fun ArchiveSearchBox(onSearch: (String) -> Unit) {
    var text by remember { mutableStateOf("") }
    val focusManager = LocalFocusManager.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 44.dp)
            .background(LoggedInPalette.SurfaceRaised, RoundedCornerShape(4.dp))
            .border(1.dp, LoggedInPalette.Line, RoundedCornerShape(4.dp))
            .padding(horizontal = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        MonoText(text = "찾기", color = LoggedInPalette.Command, bold = true, size = 13, modifier = Modifier.clearAndSetSemantics {})
        Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
            if (text.isEmpty()) {
                MonoText(
                    text = SEARCH_PLACEHOLDER,
                    color = LoggedInPalette.InkMuted,
                    size = 13,
                    modifier = Modifier.clearAndSetSemantics {},
                )
            }
            BasicTextField(
                value = text,
                onValueChange = { text = it },
                singleLine = true,
                textStyle = TextStyle(color = LoggedInPalette.Ink, fontFamily = FontFamily.Monospace, fontSize = 13.sp),
                cursorBrush = SolidColor(LoggedInPalette.Prompt),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = {
                    val query = text.trim()
                    if (query.isNotEmpty()) {
                        focusManager.clearFocus()
                        onSearch(query)
                    }
                }),
                modifier = Modifier
                    .fillMaxWidth()
                    .semantics { contentDescription = "보관함에서 찾기" }
                    .testTag("archiveSearchField"),
            )
        }
    }
}

private const val TRASH_COMMAND = "휴지통"
private const val SEARCH_PLACEHOLDER = "낱말 또는 #태그"

@Composable
private fun SectionChip(
    entry: ArchiveSectionEntry,
    isCurrent: Boolean,
    onSelect: (ArchiveFilterValue) -> Unit,
    testTag: String? = null,
    spokenLabel: String? = null,
) {
    val shape = RoundedCornerShape(999.dp)
    Box(
        modifier = Modifier
            .heightIn(min = 44.dp)
            .clickable(role = Role.Button) { onSelect(entry.filter) }
            .clearAndSetSemantics {
                contentDescription = spokenLabel ?: entry.count?.let { "${entry.label} ${it}건" } ?: entry.label
                selected = isCurrent
                role = Role.Button
            }
            .then(if (testTag != null) Modifier.testTag(testTag) else Modifier),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            modifier = Modifier
                .background(if (isCurrent) LoggedInPalette.Select else LoggedInPalette.SurfaceRaised, shape)
                .border(1.dp, if (isCurrent) LoggedInPalette.Command else LoggedInPalette.Line, shape)
                .padding(horizontal = 12.dp, vertical = 6.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            MonoText(text = entry.label, color = if (isCurrent) LoggedInPalette.Command else LoggedInPalette.Ink, size = 13)
            entry.count?.let { MonoText(text = "$it", color = LoggedInPalette.InkMuted, size = 12) }
        }
    }
}
