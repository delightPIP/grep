package com.unwrap.grep.feature.loggedin.ui

/** 보관함 목록의 자료 한 행(시안 `MList.dc.html`). */
data class ArchiveItemRow(
    val number: Int,
    val title: String,
    val meta: String,
    val summary: String?,
    val summaryIsWarning: Boolean,
    val tags: List<String>,
    val isPicked: Boolean = false,
    /** 고른 것 줄의 `<종류 낱말> <번호>`(ARC-003 규칙 14). */
    val pickTag: String = "$number",
    /** 이미지 격자 칸 그림(목록 `previewUrl`, 서명 10분, #305). 이미지가 아니면 null. */
    val previewUrl: String? = null,
)

/** 보관함 목록을 무엇으로 거르는지(core `ArchiveFilter`). 구역을 누르면 이 값으로 `select`를 보낸다. */
sealed interface ArchiveFilterValue {
    data object All : ArchiveFilterValue

    /** 자동 묶음. `group`은 `format`·`source`·`date`·`tag`. */
    data class Auto(val group: String, val value: String) : ArchiveFilterValue

    data class Bundle(val name: String) : ArchiveFilterValue

    data class SavedSearch(val query: String) : ArchiveFilterValue
}

/** 자동 묶음 한 줄(core `AutoGroupEntry`). `value`의 표시 낱말은 구역 뷰가 정한다. */
data class ArchiveAutoGroupEntry(val group: String, val value: String, val count: Int)

/** 이름과 건수(묶음·찾아둔 검색). */
data class ArchiveNamedCount(val name: String, val count: Int)

/** 보관함 구역에 쓸 값(ARC-007). 문구와 배치는 `ArchiveSectionsView`가 정한다. */
data class ArchiveSections(
    val groups: List<ArchiveAutoGroupEntry> = emptyList(),
    val bundles: List<ArchiveNamedCount> = emptyList(),
    val savedSearches: List<ArchiveNamedCount> = emptyList(),
    val filter: ArchiveFilterValue = ArchiveFilterValue.All,
    /** [filter]와 함께 거는 날짜(터미널 시점 F22 낱말, ARC-007 규칙 12). 없으면 null. */
    val period: String? = null,
)

/** 보관함 순수 뷰가 그리는 값 전체. */
data class ArchivePresentation(
    val statusText: String = "자료",
    val items: List<ArchiveItemRow> = emptyList(),
    val pickedCount: Int = 0,
    val pickedSummary: String = "",
    val isLoading: Boolean = false,
    val isLoadingMore: Boolean = false,
    val hasMore: Boolean = false,
    val errorMessage: String? = null,
    /** 보관함에서 고르기 확인 실패 시 다시 시도할 명령(U16-A-11). */
    val pickError: String? = null,
    val sections: ArchiveSections = ArchiveSections(),
    /** 자세히 보기 칸으로 연 자료 번호. 닫혀 있으면 null. */
    val openedNumber: Int? = null,
    /** 찾기 칸에 넣어 보고 있는 검색어. 구역에서 연 저장한 찾기와 머리줄이 다르다(ARC-012 규칙 10·11). */
    val typedQuery: String? = null,
)

/** 설정 탭 순수 뷰가 그리는 값 전체(시안 `MobileSettings.dc.html` M10). */
data class SettingsPresentation(
    val accountLabel: String? = null,
    val accountDetail: String? = null,
    val isSigningOut: Boolean = false,
    val loadFailed: Boolean = false,
    val appVersionLabel: String = "그렙 0.1",
    val connections: List<SettingsConnectionRow> = emptyList(),
)

/** AI 도구 연결 한 줄(core `ConnectionEntry`). 날짜는 받은 ISO 시각 그대로이고 표시는 연결 구역이 정한다. */
data class SettingsConnectionRow(
    val number: Int,
    val client: String,
    val connectedAt: String,
    val lastReadAt: String?,
)
