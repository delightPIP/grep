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
 * 보관함 구역(ARC-007, 웹 `ArchiveSections`). 휴대폰에서는 무리를 가로로 넘기는 한 줄로 두고, 그 아래에 지금 거르는 이름을 쓴다.
 * 구역을 누르면 `onSelect(거르기)`를 부른다. 전체 말고 고를 것이 없으면 그리지 않는다.
 */
@Composable
internal fun ArchiveSectionsView(sections: ArchiveSections, onSelect: (ArchiveFilterValue) -> Unit) {
    val groups = archiveSectionGroups(sections)
    if (groups.size == 1 && sections.filter == ArchiveFilterValue.All) return
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(LoggedInPalette.Surface)
            .padding(top = 8.dp, bottom = 4.dp)
            .testTag("archiveSections"),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            groups.forEach { group ->
                group.title?.let { MonoText(text = "$it:", color = LoggedInPalette.InkMuted, size = 12, modifier = Modifier.padding(start = 6.dp)) }
                group.entries.forEach { entry ->
                    SectionChip(entry = entry, isCurrent = entry.filter == sections.filter, onSelect = onSelect)
                }
            }
        }
        MonoText(
            text = archiveFilterTitle(sections.filter),
            color = LoggedInPalette.Ink,
            bold = true,
            size = 13,
            modifier = Modifier.padding(horizontal = 16.dp).testTag("archiveFilterTitle"),
        )
    }
}

@Composable
private fun SectionChip(entry: ArchiveSectionEntry, isCurrent: Boolean, onSelect: (ArchiveFilterValue) -> Unit) {
    val shape = RoundedCornerShape(999.dp)
    Box(
        modifier = Modifier
            .heightIn(min = 44.dp)
            .clickable(role = Role.Button) { onSelect(entry.filter) }
            .semantics {
                contentDescription = entry.count?.let { "${entry.label} ${it}건" } ?: entry.label
                selected = isCurrent
            },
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
