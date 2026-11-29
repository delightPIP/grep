package com.unwrap.grep.feature.loggedin.adapter

import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.unwrap.grep.core.rememberAttachedHandle
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveView
import com.unwrap.grep.feature.loggedin.ui.LoggedInTabContainer
import com.unwrap.grep.feature.loggedin.ui.SettingsView
import com.unwrap.grep.swiftbridge.ArchiveScreenHandle
import com.unwrap.grep.swiftbridge.ArchiveViewBridge
import com.unwrap.grep.swiftbridge.SettingsScreenHandle
import com.unwrap.grep.swiftbridge.SettingsViewBridge
import java.util.Optional

/** Swift 보관함 화면 핸들을 모델의 `ArchiveActions`로 감싸고, 받은 상태를 모델에 넘긴다. */
private class SwiftArchiveBridge : ArchiveActions, ArchiveViewBridge {
    var handle: ArchiveScreenHandle? = null
    var onState: (ArchiveStateValue?) -> Unit = {}

    override fun render(stateJson: String) = onState(decodeArchiveState(stateJson))
    override fun open() { handle?.open() }
    override fun more() { handle?.more() }
    override fun selectPeriod(period: String?) {
        handle?.selectPeriod(Optional.ofNullable(period))
    }

    override fun select(filter: ArchiveFilterValue) {
        val handle = handle ?: return
        when (filter) {
            ArchiveFilterValue.All -> handle.select("all", Optional.empty(), Optional.empty())
            is ArchiveFilterValue.Auto -> handle.select("auto", Optional.of(filter.group), Optional.of(filter.value))
            is ArchiveFilterValue.Bundle -> handle.select("bundle", Optional.empty(), Optional.of(filter.name))
            is ArchiveFilterValue.SavedSearch -> handle.select("savedSearch", Optional.empty(), Optional.of(filter.query))
        }
    }
}

/** Swift 설정 화면 핸들을 모델의 `SettingsActions`로 감싸고, 받은 상태를 모델에 넘긴다. */
private class SwiftSettingsBridge : SettingsActions, SettingsViewBridge {
    var handle: SettingsScreenHandle? = null
    var onState: (SettingsStateValue?) -> Unit = {}

    override fun render(stateJson: String) = onState(decodeSettingsState(stateJson))
    override fun open() { handle?.open() }
}

/**
 * core 보관함·설정 RIB 화면에 붙은 탭 모델을 만든다(#217). 두 화면은 화면 트리에 오르지 않아
 * Swift 핸들이 지금 로그인한 세션의 화면을 찾아 붙는다. 화면이 컴포지션을 떠나면 뗀다.
 */
@Composable
fun rememberSwiftLoggedInTabsModel(sendCommand: (String) -> Unit, stageCommand: (String) -> Unit = {}): LoggedInTabsModel {
    val archive = remember { SwiftArchiveBridge() }
    val settings = remember { SwiftSettingsBridge() }
    val model = remember {
        LoggedInTabsModel(
            archiveActions = archive,
            settingsActions = settings,
            sendCommand = sendCommand,
            stageCommand = stageCommand,
        ).also {
            archive.onState = it::applyArchiveState
            settings.onState = it::applySettingsState
        }
    }
    rememberAttachedHandle(
        create = { ArchiveScreenHandle.init(it) },
        attach = {
            archive.handle = it
            it.attach(archive)
        },
        detach = {
            it.detach()
            archive.handle = null
        },
    )
    rememberAttachedHandle(
        create = { SettingsScreenHandle.init(it) },
        attach = {
            settings.handle = it
            it.attach(settings)
        },
        detach = {
            it.detach()
            settings.handle = null
        },
    )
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
        modifier = modifier,
        terminalContent = { terminalContent(model.terminalScrollToBottomTrigger) },
        archiveContent = {
            ArchiveView(
                presentation = model.archivePresentation,
                onRefresh = model::refreshArchive,
                onLoadMore = model::loadMoreArchive,
                scrollToTopTrigger = model.archiveScrollToTopTrigger,
                onTogglePick = model::togglePick,
                onMovePickedToTerminal = model::moveToTerminalForHandoff,
                onClearPicked = model::clearPicked,
                onStageBundle = model::stageBundleForPicked,
                listState = archiveListState,
                onSelectFilter = model::selectArchiveFilter,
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
                onSignOut = model::requestSignOut,
                resetToRootTrigger = model.settingsResetToRootTrigger,
                onModalVisibilityChange = { isSettingsModalPresented = it },
                scrollState = settingsScrollState,
                onRun = model::run,
            )
        },
    )
}
