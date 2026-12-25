package com.unwrap.grep.feature.loggedin.adapter

import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewmodel.compose.viewModel
import com.unwrap.grep.core.AppChannel
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveView
import com.unwrap.grep.feature.loggedin.ui.LoggedInTabContainer
import com.unwrap.grep.feature.loggedin.ui.SettingsView
import com.unwrap.grep.generated.ArchiveChannelScreen
import com.unwrap.grep.generated.ArchiveFilter
import com.unwrap.grep.generated.ArchiveViewAction
import com.unwrap.grep.generated.AutoGroup
import com.unwrap.grep.generated.SettingsChannelScreen
import com.unwrap.grep.generated.SettingsViewAction
import com.unwrap.grep.generated.TerminalSlots

/** 보관함 채널 화면을 모델의 `ArchiveActions`로 감싼다. 화면이 없으면(아직 안 올라왔으면) 액션을 버린다. */
private class ChannelArchiveActions : ArchiveActions {
    var screen: ArchiveChannelScreen? = null

    override fun open() = dispatch(ArchiveViewAction.Open)
    override fun more() = dispatch(ArchiveViewAction.More)
    override fun selectPeriod(period: String?) = dispatch(ArchiveViewAction.SelectPeriod(period))
    override fun thumbnailFailed() = dispatch(ArchiveViewAction.ThumbnailFailed)

    override fun select(filter: ArchiveFilterValue) {
        val value = when (filter) {
            ArchiveFilterValue.All -> ArchiveFilter.All
            is ArchiveFilterValue.Auto -> ArchiveFilter.Auto(group = AutoGroup.fromJsonValue(filter.group), value = filter.value)
            is ArchiveFilterValue.Bundle -> ArchiveFilter.Bundle(name = filter.name)
            is ArchiveFilterValue.SavedSearch -> ArchiveFilter.SavedSearch(query = filter.query)
        }
        dispatch(ArchiveViewAction.Select(value))
    }

    private fun dispatch(action: ArchiveViewAction) {
        screen?.dispatch?.invoke(action)
    }
}

/** 설정 채널 화면을 모델의 `SettingsActions`로 감싼다. */
private class ChannelSettingsActions : SettingsActions {
    var screen: SettingsChannelScreen? = null

    override fun open() {
        screen?.dispatch?.invoke(SettingsViewAction.Open)
    }
}

/**
 * 액티비티를 다시 만들 때(화면 회전 등) 앞 탭 모델의 값을 새 모델에 넘긴다(U16-A-06).
 * ViewModel이라 프로세스와 함께 사라진다. core 트리(`RibTreeViewModel`)와 수명이 같다.
 */
internal class LoggedInTabsSnapshotHolder : ViewModel() {
    var screenId: String? = null
    var snapshot: LoggedInTabsSnapshot? = null
}

/**
 * core 보관함·설정 RIB 화면에 붙은 탭 모델을 만든다(#217). 두 화면은 터미널 화면의 자리(`TerminalSlots`)에 올라온다.
 * 받은 상태는 모델에 넘기고, 모델의 액션은 지금 올라와 있는 화면으로 보낸다.
 */
@Composable
fun rememberChannelLoggedInTabsModel(
    /** 터미널 채널 화면 id. 같은 화면을 다시 그릴 때만 앞 값을 잇는다(다시 로그인하면 새 화면이다). */
    terminalScreenId: String,
    slots: TerminalSlots,
    sendCommand: (String) -> Unit,
    stageCommand: (String) -> Unit = {},
): LoggedInTabsModel {
    val archive = remember { ChannelArchiveActions() }
    val settings = remember { ChannelSettingsActions() }
    val holder: LoggedInTabsSnapshotHolder = viewModel()
    val model = remember(terminalScreenId) {
        LoggedInTabsModel(
            archiveActions = archive,
            settingsActions = settings,
            sendCommand = sendCommand,
            stageCommand = stageCommand,
            restored = holder.snapshot.takeIf { holder.screenId == terminalScreenId },
        )
    }
    DisposableEffect(model) {
        onDispose {
            holder.screenId = terminalScreenId
            holder.snapshot = model.snapshot()
        }
    }
    val archiveScreen = slots.archive?.let(AppChannel::screen) as? ArchiveChannelScreen
    val settingsScreen = slots.settings?.let(AppChannel::screen) as? SettingsChannelScreen
    archive.screen = archiveScreen
    settings.screen = settingsScreen
    LaunchedEffect(archiveScreen?.state) { model.applyArchiveState(decodeArchiveState(archiveScreen?.state)) }
    LaunchedEffect(settingsScreen?.state) { model.applySettingsState(decodeSettingsState(settingsScreen?.state)) }
    return model
}

/**
 * 하단 탭 컨테이너에 터미널·보관함·설정 화면을 엮는다(MOB-001).
 * 보관함 보던 위치와 설정 스크롤은 탭을 옮겨도 남도록 여기서 쥔다(규칙 6).
 */
@Composable
fun LoggedInTabsScreen(
    model: LoggedInTabsModel,
    modifier: Modifier = Modifier,
    hasPendingConfirm: Boolean = false,
    /** 보관함 자세히 보기 칸의 내용. 조립 쪽이 터미널의 자세히 보기 그리기를 넣는다. */
    archiveDetailContent: @Composable (number: Int) -> Unit = {},
    terminalContent: @Composable (scrollToBottomTrigger: Int) -> Unit,
) {
    var isSettingsModalPresented by remember { mutableStateOf(false) }
    val archiveListState = rememberLazyListState()
    val settingsScrollState = rememberScrollState()

    LaunchedEffect(model) { model.openSelectedTabIfNeeded() }

    LoggedInTabContainer(
        selectedTab = model.selectedTab,
        onSelectTab = model::select,
        isSelecting = model.archivePresentation.pickedCount > 0,
        isModalPresented = isSettingsModalPresented,
        onReselect = model::reselect,
        onClearSelection = model::clearPicked,
        modifier = modifier,
        terminalContent = { terminalContent(model.terminalScrollToBottomTrigger) },
        archiveContent = {
            ArchiveView(
                presentation = model.archivePresentation,
                onRefresh = model::refreshArchive,
                onLoadMore = model::loadMoreArchive,
                scrollToTopTrigger = model.archiveScrollToTopTrigger,
                onTogglePick = model::togglePick,
                onRetryPick = model::retryPick,
                onThumbnailFailed = model::onThumbnailFailed,
                onMovePickedToTerminal = model::moveToTerminalForHandoff,
                onClearPicked = model::clearPicked,
                onStageBundle = model::stageBundleForPicked,
                listState = archiveListState,
                onSelectFilter = model::selectArchiveFilter,
                onSearch = model::searchArchive,
                onSelectPeriod = model::selectArchivePeriod,
                onGoHome = model::goArchiveHome,
                onRun = model::run,
                onOpenItem = model::openArchiveItem,
                onCloseItem = model::closeArchiveItem,
                detailContent = archiveDetailContent,
            )
        },
        settingsContent = {
            SettingsView(
                presentation = model.settingsPresentation,
                onSignOut = { model.requestSignOut(hasPendingConfirm = hasPendingConfirm) },
                onRetry = model::retrySettings,
                resetToRootTrigger = model.settingsResetToRootTrigger,
                onModalVisibilityChange = { isSettingsModalPresented = it },
                scrollState = settingsScrollState,
                onRun = model::run,
            )
        },
    )
}
