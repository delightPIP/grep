package com.unwrap.grep.feature.loggedin.adapter

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchivePresentation
import com.unwrap.grep.feature.loggedin.ui.LoggedInTab
import com.unwrap.grep.feature.loggedin.ui.SettingsPresentation

/** 보관함 RIB에 보내는 동작(core `ArchiveViewAction`). Swift `ArchiveScreenHandle`이 받고, demo·테스트는 가짜로 바꾼다. */
interface ArchiveActions {
    fun open()
    fun more()
    fun select(filter: ArchiveFilterValue)

    /** 날짜를 건다(core `selectPeriod`). null이면 날짜만 푼다(ARC-007 규칙 12). */
    fun selectPeriod(period: String?)

    /** 썸네일 주소 만료 시 한 번 다시 받는다(U16-A-14). */
    fun thumbnailFailed() {}
}

/** 설정 RIB에 보내는 동작(core `SettingsViewAction`). */
fun interface SettingsActions {
    fun open()
}

/**
 * 하단 탭 3개(터미널·보관함·설정)의 상태(MOB-001). 보관함·설정 값은 core `Archive`·`Settings` RIB이 주고(#217),
 * 이 모델은 그 상태를 화면 값으로 바꾸고 탭을 열 때 `open`을 보낸다. 세션 만료는 core가 처리한다.
 * 선택은 터미널 코어가 갖고(MOB-001 규칙 7), 보관함 체크·해제·로그아웃과 설정 행 동작은 터미널 명령으로 보낸다.
 */
class LoggedInTabsModel(
    private val archiveActions: ArchiveActions,
    private val settingsActions: SettingsActions,
    private val sendCommand: (String) -> Unit,
    initialTab: LoggedInTab = LoggedInTab.TERMINAL,
    /** 명령을 실행하지 않고 터미널 입력줄에 찍는다(자세히 보기 칸의 동작, ARC-011 규칙 10). */
    private val stageCommand: (String) -> Unit = {},
    /** 화면 회전 등으로 액티비티를 다시 만들 때 앞 모델이 남긴 값. core 트리는 그대로라 이어받는다. */
    restored: LoggedInTabsSnapshot? = null,
) {
    /** MOB-001 규칙 3: 앱을 열면 늘 터미널 탭에서 시작한다. 다시 만든 화면은 보던 탭을 잇는다. */
    var selectedTab by mutableStateOf(restored?.selectedTab ?: initialTab)
        private set
    var archivePresentation by mutableStateOf(
        ArchivePresentation(openedNumber = restored?.openedNumber, typedQuery = restored?.typedQuery),
    )
        private set
    var settingsPresentation by mutableStateOf(SettingsPresentation())
        private set
    var terminalScrollToBottomTrigger by mutableIntStateOf(0)
        private set
    var archiveScrollToTopTrigger by mutableIntStateOf(0)
        private set
    var settingsResetToRootTrigger by mutableIntStateOf(0)
        private set

    private var archiveState: ArchiveStateValue? = null
    private var hasOpenedArchive = restored?.hasOpenedArchive ?: false
    private var hasOpenedSettings = restored?.hasOpenedSettings ?: false
    /** 지금 받는 쪽이 `더 보기`인지. core 상태는 첫 쪽과 다음 쪽을 같은 `loading`으로 준다. */
    private var isRequestingMore = false
    private var itemCount: Int? = null
    private var pickedNumbers: Set<Int> = emptySet()

    /** 액티비티를 다시 만들 때 새 모델에 넘길 값. */
    fun snapshot() = LoggedInTabsSnapshot(
        selectedTab = selectedTab,
        openedNumber = archivePresentation.openedNumber,
        typedQuery = archivePresentation.typedQuery,
        hasOpenedArchive = hasOpenedArchive,
        hasOpenedSettings = hasOpenedSettings,
    )

    fun select(tab: LoggedInTab) {
        selectedTab = tab
        // 다른 기기에서 바뀐 자료가 보이게 들어올 때마다 첫 쪽을 새로 받는다(ARC-007 규칙 14, iOS·웹과 같음).
        if (tab == LoggedInTab.ARCHIVE) hasOpenedArchive = false
        openSelectedTabIfNeeded()
    }

    /**
     * 고른 탭의 RIB에 `open`을 보낸다. 설정 탭은 들어올 때마다 다시 받는다(U16-A-13, iOS·웹과 같음).
     * 화면을 다시 만들 때(회전 등)도 불리는데, 그때는 이미 연 보관함을 다시 받지 않는다.
     */
    fun openSelectedTabIfNeeded() {
        when (selectedTab) {
            LoggedInTab.ARCHIVE -> if (!hasOpenedArchive) {
                hasOpenedArchive = true
                isRequestingMore = false
                archiveActions.open()
            }
            LoggedInTab.SETTINGS -> {
                hasOpenedSettings = true
                settingsActions.open()
            }
            LoggedInTab.TERMINAL -> Unit
        }
    }

    /** MOB-001 규칙 8: 보고 있는 탭을 다시 누르면 각 탭의 시작 위치로 돌아간다. */
    fun reselect(tab: LoggedInTab) {
        when (tab) {
            LoggedInTab.TERMINAL -> terminalScrollToBottomTrigger += 1
            LoggedInTab.ARCHIVE -> archiveScrollToTopTrigger += 1
            LoggedInTab.SETTINGS -> settingsResetToRootTrigger += 1
        }
    }

    /** 터미널 상태(자료 수, 선택)가 바뀌면 보관함 머리 줄과 체크 칸을 맞춘다. */
    fun updateTerminalContext(itemCount: Int?, pickedNumbers: Set<Int>) {
        if (this.itemCount == itemCount && this.pickedNumbers == pickedNumbers) return
        this.itemCount = itemCount
        this.pickedNumbers = pickedNumbers
        rebuildArchive()
    }

    /** core 보관함 상태를 받았다. 처음 열기 전이면 null. */
    fun applyArchiveState(state: ArchiveStateValue?) {
        archiveState = state
        if (state?.status != ArchiveLoadStatus.LOADING) isRequestingMore = false
        rebuildArchive()
    }

    /** core 설정 상태를 받았다. 처음 열기 전이면 null. */
    fun applySettingsState(state: SettingsStateValue?) {
        val account = state?.account
        settingsPresentation = settingsPresentation.copy(
            accountLabel = account?.let { "${providerLabel(it.authProvider)} 계정" },
            accountDetail = account?.let { "자료 ${it.itemCount}" },
            loadFailed = state?.hasError == true,
            connections = state?.connections.orEmpty(),
        )
    }

    fun retrySettings() {
        settingsActions.open()
    }

    fun retryPick() {
        archivePresentation.pickError?.let(sendCommand)
    }

    fun onThumbnailFailed() {
        archiveActions.thumbnailFailed()
    }

    fun refreshArchive() {
        if (archiveState?.status == ArchiveLoadStatus.LOADING) return
        archiveActions.open()
    }

    fun loadMoreArchive() {
        val state = archiveState ?: return
        if (!state.hasMore || state.status == ArchiveLoadStatus.LOADING) return
        isRequestingMore = true
        archiveActions.more()
    }

    /** 구역에서 거를 것을 골랐다. */
    fun selectArchiveFilter(filter: ArchiveFilterValue) {
        selectFilter(filter, typedQuery = null)
    }

    /**
     * 찾기 칸에 검색어를 넣었다. core의 거르기 값은 구역에서 연 저장한 찾기와 같아서, 넣은 검색어를 기억해 머리줄을 가른다
     * (ARC-012 규칙 10·11).
     */
    fun searchArchive(query: String) {
        selectFilter(ArchiveFilterValue.SavedSearch(query), typedQuery = query)
    }

    private fun selectFilter(filter: ArchiveFilterValue, typedQuery: String?) {
        archivePresentation = archivePresentation.copy(typedQuery = typedQuery)
        archiveActions.select(filter)
    }

    /** 날짜 칩. 걸린 날짜를 다시 누르면 뷰가 null을 넘긴다(ARC-007 규칙 12). */
    fun selectArchivePeriod(period: String?) {
        archiveActions.selectPeriod(period)
    }

    /**
     * `‹ 보관함`: 날짜와 조건을 모두 풀고 첫 화면으로 돌아간다(ARC-007 규칙 13).
     * 날짜를 먼저 푼다. 전체는 날짜와 겹쳐 걸리므로 전체를 먼저 고르면 날짜가 남는다(웹 `ArchiveEnteredHead`와 같다).
     */
    fun goArchiveHome() {
        val sections = archiveState?.sections ?: return
        if (sections.period != null) archiveActions.selectPeriod(null)
        if (sections.filter != ArchiveFilterValue.All) archiveActions.select(ArchiveFilterValue.All)
    }

    fun togglePick(number: Int) {
        sendCommand(if (number in pickedNumbers) "고르기 빼기 $number" else "고르기 $number")
    }

    fun clearPicked() {
        sendCommand(CLEAR_PICKED_COMMAND)
    }

    /** MOB-001 규칙 7: 보관함에서 고른 자료를 터미널에서 넘긴다. */
    fun moveToTerminalForHandoff() {
        selectedTab = LoggedInTab.TERMINAL
    }

    /** 탭의 동작을 터미널 명령으로 실행하고 결과를 보도록 터미널 탭으로 옮긴다(웹 `settings.tsx`의 `onRun`과 같다). */
    fun run(command: String) {
        sendCommand(command)
        selectedTab = LoggedInTab.TERMINAL
    }

    /** 보관함에서 자료를 연다. 탭을 옮기지 않고 `열기 <번호>`를 실행해 터미널에 자세히 보기 줄을 받는다. */
    fun openArchiveItem(number: Int) {
        archivePresentation = archivePresentation.copy(openedNumber = number)
        sendCommand("열기 $number")
    }

    /** 자세히 보기 칸을 닫는다. 화면에서만 닫고 명령은 남기지 않는다(ARC-011 규칙 14). */
    fun closeArchiveItem() {
        archivePresentation = archivePresentation.copy(openedNumber = null)
    }

    /** 자세히 보기 칸의 동작: 명령을 터미널 입력줄에 찍고 터미널 탭으로 옮긴다. */
    fun stageInTerminal(command: String) {
        stageCommand(command)
        selectedTab = LoggedInTab.TERMINAL
    }

    /** 선택 바 `묶음 _`: 입력줄에 `묶음 `을 찍고 터미널로 옮긴다. 이름은 사용자가 이어 친다(웹 `SelectionBar`, iOS #313). */
    fun stageBundleForPicked() {
        stageInTerminal(BUNDLE_PREFILL)
    }

    fun requestSignOut(hasPendingConfirm: Boolean = false) {
        if (settingsPresentation.isSigningOut) return
        settingsPresentation = settingsPresentation.copy(isSigningOut = true)
        // U16-A-01: 확인 대기 중이면 먼저 취소한 뒤 이 기기 로그아웃을 보낸다.
        if (hasPendingConfirm) sendCommand("취소")
        sendCommand(SIGN_OUT_COMMAND)
    }

    private fun rebuildArchive() {
        val state = archiveState
        val shown = state?.rows.orEmpty().map { it.copy(isPicked = it.number in pickedNumbers) }
        // ARC-003 규칙 14: `PDF 25 · 글 12 · example.com 3`(iOS·웹과 같다).
        val pickedSummary = shown.filter { it.isPicked }.joinToString(" · ") { it.pickTag }
        val count = state?.total ?: itemCount
        val loading = state?.status == ArchiveLoadStatus.LOADING
        val statusText = when {
            count != null -> "자료 $count"
            state != null && !loading -> if (state.hasMore) "자료 ${shown.size}+" else "자료 ${shown.size}"
            else -> "자료"
        }
        archivePresentation = archivePresentation.copy(
            statusText = statusText,
            items = shown,
            pickedCount = pickedNumbers.size,
            pickedSummary = pickedSummary.ifEmpty { "${pickedNumbers.size}건 선택됨" },
            isLoading = loading && !isRequestingMore,
            isLoadingMore = loading && isRequestingMore,
            hasMore = state?.hasMore == true,
            errorMessage = if (state?.status == ArchiveLoadStatus.ERROR) LOAD_FAILED_MESSAGE else null,
            pickError = state?.pickError,
            sections = state?.sections ?: archivePresentation.sections,
        )
    }

    private fun providerLabel(authProvider: String): String = when (authProvider) {
        "google" -> "Google"
        "github" -> "GitHub"
        else -> authProvider
    }

    companion object {
        const val SIGN_OUT_COMMAND = "로그아웃"
        const val CLEAR_PICKED_COMMAND = "고르기 비우기"
        const val BUNDLE_PREFILL = "묶음 "

        /** shortcut: 웹·iOS 보관함 탭과 같은 문구. 정책 문구가 생기면 바꾼다. */
        const val LOAD_FAILED_MESSAGE = "불러오기 안 됨"
    }
}

/**
 * 탭 모델이 액티비티를 다시 만들어도 잇는 값(U16-A-06). 프로세스가 죽으면 core 트리도 새로 시작하므로 잇지 않는다.
 * 보관함·설정 목록은 core가 들고 있어 여기에 없다.
 */
data class LoggedInTabsSnapshot(
    val selectedTab: LoggedInTab,
    val openedNumber: Int?,
    val typedQuery: String?,
    val hasOpenedArchive: Boolean,
    val hasOpenedSettings: Boolean,
)
