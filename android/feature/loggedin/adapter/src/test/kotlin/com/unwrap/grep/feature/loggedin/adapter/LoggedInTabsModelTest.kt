package com.unwrap.grep.feature.loggedin.adapter

import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveItemRow
import com.unwrap.grep.feature.loggedin.ui.ArchiveSections
import com.unwrap.grep.feature.loggedin.ui.LoggedInTab
import com.unwrap.grep.feature.loggedin.ui.SettingsConnectionRow
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private class FakeArchiveActions : ArchiveActions {
    val sent = mutableListOf<String>()

    override fun open() { sent += "open" }
    override fun more() { sent += "more" }
    override fun select(filter: ArchiveFilterValue) { sent += "select $filter" }
    override fun selectPeriod(period: String?) { sent += "period $period" }
}

private fun row(number: Int) = ArchiveItemRow(
    number = number,
    title = "자료 $number",
    meta = "a.com",
    summary = null,
    summaryIsWarning = false,
    tags = emptyList(),
    pickTag = "a.com $number",
)

private fun archive(
    rows: List<ArchiveItemRow> = emptyList(),
    hasMore: Boolean = false,
    status: ArchiveLoadStatus = ArchiveLoadStatus.IDLE,
) = ArchiveStateValue(rows = rows, hasMore = hasMore, status = status, sections = ArchiveSections())

class LoggedInTabsModelTest {
    private val archiveActions = FakeArchiveActions()
    private var settingsOpenCount = 0
    private val commands = mutableListOf<String>()
    private val staged = mutableListOf<String>()
    private val model = LoggedInTabsModel(
        archiveActions = archiveActions,
        settingsActions = { settingsOpenCount += 1 },
        sendCommand = { commands += it },
        stageCommand = { staged += it },
    )

    @Test
    fun 모델을만들었을때_시작탭을확인하면_터미널이고아무것도열지않는지() {
        // given & when & then
        assertEquals(LoggedInTab.TERMINAL, model.selectedTab)
        assertTrue(archiveActions.sent.isEmpty())
        assertEquals(0, settingsOpenCount)
    }

    @Test
    fun 보관함에서자료를열어둔채화면을다시만들때_새모델이이어받으면_탭과열린자료가남고열기를다시보내지않는지() {
        // given: 보관함 탭에서 7번 자세히 보기를 열었다
        model.select(LoggedInTab.SETTINGS)
        model.select(LoggedInTab.ARCHIVE)
        model.openArchiveItem(7)
        val saved = model.snapshot()
        val newArchive = FakeArchiveActions()
        var newSettingsOpenCount = 0

        // when: 화면 회전으로 모델을 새로 만든다(core 트리는 그대로)
        val recreated = LoggedInTabsModel(
            archiveActions = newArchive,
            settingsActions = { newSettingsOpenCount += 1 },
            sendCommand = {},
            restored = saved,
        )
        recreated.openSelectedTabIfNeeded()
        recreated.select(LoggedInTab.SETTINGS)

        // then: 보관함은 다시 열지 않고, 설정은 탭에 들어올 때마다 다시 받는다(U16-A-13)
        assertEquals(LoggedInTab.SETTINGS, recreated.selectedTab)
        assertEquals(7, recreated.archivePresentation.openedNumber)
        assertTrue(newArchive.sent.isEmpty())
        assertEquals(1, newSettingsOpenCount)
    }

    @Test
    fun 보관함과설정을오갈때_탭에들어갈때마다_RIB에열기를보내는지() {
        // given & when
        model.select(LoggedInTab.ARCHIVE)
        model.select(LoggedInTab.SETTINGS)
        model.select(LoggedInTab.ARCHIVE)
        model.select(LoggedInTab.SETTINGS)

        // then: 다른 기기에서 바뀐 자료가 보이게 첫 쪽을 새로 받는다(ARC-007 규칙 14)
        assertEquals(listOf("open", "open"), archiveActions.sent)
        assertEquals(2, settingsOpenCount)
    }

    @Test
    fun 보관함을보고있을때_보관함탭을다시누르면_맨위로만가고새로받지않는지() {
        // given
        model.select(LoggedInTab.ARCHIVE)

        // when
        model.reselect(LoggedInTab.ARCHIVE)

        // then
        assertEquals(listOf("open"), archiveActions.sent)
        assertEquals(1, model.archiveScrollToTopTrigger)
    }

    @Test
    fun 더보기를받던중에탭을옮겼을때_보관함에다시들어오면_더보기가아닌첫쪽을받는중으로그리는지() {
        // given
        model.select(LoggedInTab.ARCHIVE)
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true))
        model.loadMoreArchive()
        model.select(LoggedInTab.TERMINAL)

        // when
        model.select(LoggedInTab.ARCHIVE)
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true, status = ArchiveLoadStatus.LOADING))

        // then
        assertEquals(listOf("open", "more", "open"), archiveActions.sent)
        assertTrue(model.archivePresentation.isLoading)
        assertFalse(model.archivePresentation.isLoadingMore)
    }

    @Test
    fun 첫쪽을받는중일때_보관함을그리면_불러오는중이고더보기중은아닌지() {
        // given & when
        model.applyArchiveState(archive(status = ArchiveLoadStatus.LOADING))

        // then
        assertTrue(model.archivePresentation.isLoading)
        assertFalse(model.archivePresentation.isLoadingMore)
        assertEquals("자료", model.archivePresentation.statusText)
    }

    @Test
    fun 다음쪽이있는상태를받을때_보관함을그리면_행과머리줄과더보기를채우는지() {
        // given & when
        model.applyArchiveState(archive(rows = listOf(row(9), row(8)), hasMore = true))

        // then
        val presentation = model.archivePresentation
        assertFalse(presentation.isLoading)
        assertEquals(listOf(9, 8), presentation.items.map { it.number })
        assertEquals("자료 2+", presentation.statusText)
        assertTrue(presentation.hasMore)
    }

    @Test
    fun 더보기를누를때_RIB에더보기를보내고받는중은더보기로그리는지() {
        // given
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true))

        // when
        model.loadMoreArchive()
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true, status = ArchiveLoadStatus.LOADING))

        // then
        assertEquals(listOf("more"), archiveActions.sent)
        assertTrue(model.archivePresentation.isLoadingMore)
        assertFalse(model.archivePresentation.isLoading)
    }

    @Test
    fun 다음쪽이없거나받는중일때_더보기를누르면_보내지않는지() {
        // given
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = false))
        model.loadMoreArchive()
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true, status = ArchiveLoadStatus.LOADING))

        // when
        model.loadMoreArchive()

        // then
        assertTrue(archiveActions.sent.isEmpty())
    }

    @Test
    fun 불러오기가실패한상태일때_보관함을그리면_오류문구를쓰고다시시도하면열기를보내는지() {
        // given
        model.applyArchiveState(archive(status = ArchiveLoadStatus.ERROR))
        assertEquals("불러오기 안 됨", model.archivePresentation.errorMessage)

        // when
        model.refreshArchive()
        model.applyArchiveState(archive(rows = listOf(row(1))))

        // then
        assertEquals(listOf("open"), archiveActions.sent)
        assertNull(model.archivePresentation.errorMessage)
    }

    @Test
    fun 구역을고를때_RIB에거르기를그대로보내는지() {
        // given & when
        model.selectArchiveFilter(ArchiveFilterValue.Bundle("발표"))

        // then
        assertEquals(listOf("select ${ArchiveFilterValue.Bundle("발표")}"), archiveActions.sent)
    }

    @Test
    fun 찾기칸에검색어를넣을때_상태를받으면_RIB에찾기를보내고넣은검색어가남는지() {
        // given
        model.searchArchive("텀블러 캠페인")

        // when
        model.applyArchiveState(
            archive().copy(sections = ArchiveSections(filter = ArchiveFilterValue.SavedSearch("텀블러 캠페인"))),
        )

        // then
        assertEquals(listOf("select ${ArchiveFilterValue.SavedSearch("텀블러 캠페인")}"), archiveActions.sent)
        assertEquals("텀블러 캠페인", model.archivePresentation.typedQuery)
    }

    @Test
    fun 찾기칸으로찾은적이있을때_구역에서같은저장한찾기를열면_넣은검색어를지우는지() {
        // given: 구역에서 연 것은 머리줄에 `지우기`를 둔다(ARC-012 규칙 11)
        model.searchArchive("텀블러 캠페인")

        // when
        model.selectArchiveFilter(ArchiveFilterValue.SavedSearch("텀블러 캠페인"))

        // then
        assertNull(model.archivePresentation.typedQuery)
    }

    @Test
    fun 찾기칸으로찾은채화면을다시만들때_새모델이이어받으면_넣은검색어가남는지() {
        // given
        model.searchArchive("텀블러 캠페인")

        // when: 화면 회전으로 모델을 새로 만든다(core 트리는 그대로)
        val recreated = LoggedInTabsModel(
            archiveActions = FakeArchiveActions(),
            settingsActions = {},
            sendCommand = {},
            restored = model.snapshot(),
        )

        // then
        assertEquals("텀블러 캠페인", recreated.archivePresentation.typedQuery)
    }

    @Test
    fun 날짜칩을누를때_RIB에날짜를그대로보내는지() {
        // given & when
        model.selectArchivePeriod("지난주")
        model.selectArchivePeriod(null)

        // then
        assertEquals(listOf("period 지난주", "period null"), archiveActions.sent)
    }

    @Test
    fun 날짜와조건이걸린채로보관함으로돌아갈때_날짜를먼저풀고전체를고르는지() {
        // given
        model.applyArchiveState(
            archive().copy(sections = ArchiveSections(filter = ArchiveFilterValue.Auto("format", "image"), period = "오늘")),
        )

        // when
        model.goArchiveHome()

        // then
        assertEquals(listOf("period null", "select ${ArchiveFilterValue.All}"), archiveActions.sent)
    }

    @Test
    fun 날짜만걸린채로보관함으로돌아갈때_날짜만푸는지() {
        // given
        model.applyArchiveState(archive().copy(sections = ArchiveSections(period = "오늘")))

        // when
        model.goArchiveHome()

        // then
        assertEquals(listOf("period null"), archiveActions.sent)
    }

    @Test
    fun 터미널이자료수를알때_보관함머리줄을만들면_터미널자료수를쓰는지() {
        // given
        model.applyArchiveState(archive(rows = listOf(row(9)), hasMore = true))

        // when
        model.updateTerminalContext(itemCount = 40, pickedNumbers = emptySet())

        // then
        assertEquals("자료 40", model.archivePresentation.statusText)
    }

    @Test
    fun 터미널선택이바뀔때_보관함을그리면_고른행과요약과개수를맞추는지() {
        // given
        model.applyArchiveState(archive(rows = listOf(row(9), row(8))))

        // when
        model.updateTerminalContext(itemCount = 2, pickedNumbers = setOf(8))

        // then
        val presentation = model.archivePresentation
        assertEquals(listOf(false, true), presentation.items.map { it.isPicked })
        assertEquals(1, presentation.pickedCount)
        assertEquals("a.com 8", presentation.pickedSummary)
    }

    @Test
    fun 설정상태를받을때_설정을그리면_계정줄과연결목록을채우는지() {
        // given
        val connection = SettingsConnectionRow(1, "Claude", "2026-11-19T16:00:00Z", null)

        // when
        model.applySettingsState(SettingsStateValue(SettingsAccountValue("github", 12), listOf(connection)))

        // then
        val presentation = model.settingsPresentation
        assertEquals("GitHub 계정", presentation.accountLabel)
        assertEquals("자료 12", presentation.accountDetail)
        assertEquals(listOf(connection), presentation.connections)
    }

    @Test
    fun 탭에서명령을실행할때_터미널로명령을보내고터미널탭으로옮기는지() {
        // given
        model.select(LoggedInTab.SETTINGS)

        // when
        model.run("휴지통")

        // then
        assertEquals(listOf("휴지통"), commands)
        assertEquals(LoggedInTab.TERMINAL, model.selectedTab)
    }

    @Test
    fun 체크칸을누를때_고르기명령을보내고이미고른자료면_빼기명령을보내는지() {
        // given
        model.updateTerminalContext(itemCount = null, pickedNumbers = setOf(8))

        // when
        model.togglePick(9)
        model.togglePick(8)
        model.clearPicked()

        // then
        assertEquals(listOf("고르기 9", "고르기 빼기 8", "고르기 비우기"), commands)
    }

    @Test
    fun 로그아웃을두번누를때_요청하면_명령을한번만보내는지() {
        // given & when
        model.requestSignOut()
        model.requestSignOut()

        // then
        assertEquals(listOf("로그아웃"), commands)
        assertTrue(model.settingsPresentation.isSigningOut)
    }

    @Test
    fun 탭을다시누를때_각탭트리거를올리고넘기기는터미널로옮기는지() {
        // given
        model.select(LoggedInTab.SETTINGS)

        // when
        model.reselect(LoggedInTab.TERMINAL)
        model.reselect(LoggedInTab.ARCHIVE)
        model.reselect(LoggedInTab.SETTINGS)
        model.moveToTerminalForHandoff()

        // then
        assertEquals(1, model.terminalScrollToBottomTrigger)
        assertEquals(1, model.archiveScrollToTopTrigger)
        assertEquals(1, model.settingsResetToRootTrigger)
        assertEquals(LoggedInTab.TERMINAL, model.selectedTab)
    }

    @Test
    fun 보관함에서자료제목을누를때_열면_탭을옮기지않고열기명령을보내고칸을여는지() {
        // given
        model.select(LoggedInTab.ARCHIVE)

        // when
        model.openArchiveItem(7)

        // then
        assertEquals(listOf("열기 7"), commands)
        assertEquals(7, model.archivePresentation.openedNumber)
        assertEquals(LoggedInTab.ARCHIVE, model.selectedTab)
    }

    @Test
    fun 자세히보기칸을닫을때_닫으면_명령없이칸만닫는지() {
        // given
        model.openArchiveItem(7)

        // when
        model.closeArchiveItem()

        // then
        assertNull(model.archivePresentation.openedNumber)
        assertEquals(listOf("열기 7"), commands)
    }

    @Test
    fun 자세히보기칸의동작칩을누를때_찍으면_입력줄에넣고터미널탭으로옮기는지() {
        // given
        model.select(LoggedInTab.ARCHIVE)

        // when
        model.stageInTerminal("고치기 7")

        // then
        assertEquals(listOf("고치기 7"), staged)
        assertTrue(commands.isEmpty())
        assertEquals(LoggedInTab.TERMINAL, model.selectedTab)
    }

    @Test
    fun 선택바의묶음을누를때_입력줄에묶음을찍고터미널탭으로옮기는지() {
        // given
        model.select(LoggedInTab.ARCHIVE)

        // when
        model.stageBundleForPicked()

        // then
        assertEquals(listOf("묶음 "), staged)
        assertTrue(commands.isEmpty())
        assertEquals(LoggedInTab.TERMINAL, model.selectedTab)
    }
}
