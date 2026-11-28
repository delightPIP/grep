package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.runtime.Composable

/**
 * 보관함 구역(ARC-007: 묶음 → 저장한 찾기 → 형식·출처·날짜·태그, #222가 채운다). 지금은 아무것도 그리지 않는다.
 * 구역을 누르면 `onSelect(거르기)`를 부른다.
 */
@Composable
internal fun ArchiveSectionsView(
    @Suppress("UNUSED_PARAMETER") sections: ArchiveSections,
    @Suppress("UNUSED_PARAMETER") onSelect: (ArchiveFilterValue) -> Unit,
) = Unit
