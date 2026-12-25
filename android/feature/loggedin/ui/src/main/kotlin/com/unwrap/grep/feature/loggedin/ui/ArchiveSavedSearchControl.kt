package com.unwrap.grep.feature.loggedin.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics

/** 찾기 결과 머리줄 끝에 두는 것(ARC-012 규칙 10·11). `command`는 터미널로 옮겨 실행할 명령이다. */
internal sealed interface SavedSearchControl {
    /** `이 찾기 저장` 버튼. */
    data class Save(val command: String) : SavedSearchControl

    /** 찾기 칸으로 찾은 검색어가 이미 저장돼 있다. 버튼 자리에 `저장한 찾기`라고만 쓴다. */
    data object Saved : SavedSearchControl

    /** 구역에서 저장한 찾기를 열었다. `지우기` 버튼. 확인은 터미널이 받는다(규칙 7). */
    data class Delete(val command: String) : SavedSearchControl
}

/** 머리줄 끝에 둘 것. 찾기 결과가 아니면 null. [typedQuery]는 찾기 칸에 넣어 보고 있는 검색어다(구역에서 열었으면 null). */
internal fun savedSearchControl(sections: ArchiveSections, typedQuery: String?): SavedSearchControl? {
    val query = (sections.filter as? ArchiveFilterValue.SavedSearch)?.query ?: return null
    return when {
        savedSearchOf(sections, query) == null -> SavedSearchControl.Save("$GATHER_COMMAND $query")
        query == typedQuery -> SavedSearchControl.Saved
        else -> SavedSearchControl.Delete("$GATHER_COMMAND $query 지우기")
    }
}

/** 이미 저장된 검색어면 그 저장한 찾기. 0건이라 구역에 없는 것도 찾는다(ARC-012 규칙 12). */
internal fun savedSearchOf(sections: ArchiveSections, query: String): ArchiveNamedCount? =
    sections.savedSearches.firstOrNull { spaceNormalized(it.name) == spaceNormalized(query) }

/** 앞뒤 공백을 지우고 낱말 사이 공백을 하나로 줄인다(ARC-012 규칙 2, 서버 `SearchTerms.normalize`와 같다). */
private fun spaceNormalized(query: String): String = query.trim().replace(Whitespace, " ")

private val Whitespace = Regex("\\s+")
private const val GATHER_COMMAND = "찾아두기"

@Composable
internal fun SavedSearchControlView(control: SavedSearchControl, onRun: (String) -> Unit) {
    when (control) {
        is SavedSearchControl.Save -> GrepUiButton(
            label = "이 찾기 저장",
            modifier = Modifier.testTag("archiveSaveSearch"),
            onClick = { onRun(control.command) },
        )
        SavedSearchControl.Saved -> MonoText(
            text = "저장한 찾기",
            color = LoggedInPalette.InkMuted,
            size = 13,
            modifier = Modifier.testTag("archiveSavedSearch"),
        )
        is SavedSearchControl.Delete -> GrepUiButton(
            label = "지우기",
            modifier = Modifier.testTag("archiveDeleteSearch").semantics { contentDescription = "저장한 찾기 지우기" },
            kind = GrepButtonKind.DANGER,
            onClick = { onRun(control.command) },
        )
    }
}
