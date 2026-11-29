package com.unwrap.grep.feature.loggedin.demo

import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import com.unwrap.grep.feature.loggedin.adapter.ArchiveActions
import com.unwrap.grep.feature.loggedin.adapter.ArchiveLoadStatus
import com.unwrap.grep.feature.loggedin.adapter.ArchiveStateValue
import com.unwrap.grep.feature.loggedin.adapter.LoggedInTabsModel
import com.unwrap.grep.feature.loggedin.adapter.LoggedInTabsScreen
import com.unwrap.grep.feature.loggedin.adapter.SettingsAccountValue
import com.unwrap.grep.feature.loggedin.adapter.SettingsStateValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveAutoGroupEntry
import com.unwrap.grep.feature.loggedin.ui.ArchiveFilterValue
import com.unwrap.grep.feature.loggedin.ui.ArchiveItemRow
import com.unwrap.grep.feature.loggedin.ui.ArchiveNamedCount
import com.unwrap.grep.feature.loggedin.ui.ArchiveSections
import com.unwrap.grep.feature.loggedin.ui.LoggedInTab

/** iOS `LoggedInExampleApp`(#91)과 같은 시나리오. */
enum class LoggedInDemoScenario(val label: String) {
    FULL_TABS("전체 3탭 · 터미널 시작 (보관함 25건)"),
    ARCHIVE_WITH_ITEMS("보관함 바로 보기 · 자료 있음 (더 보기)"),
    ARCHIVE_SECTIONS("보관함 구역 · 묶음·저장한 찾기·자동 묶음 (#222)"),
    ARCHIVE_EMPTY("보관함 · 자료 0건"),
    ARCHIVE_OFFLINE_THEN_RECOVER("보관함 · 연결 끊김 (다시 시도 복구)"),
    SETTINGS_SIGN_OUT("설정 바로 보기 · 로그아웃 확인"),
}

class LoggedInDemoViewModel : ViewModel() {
    var activeScenario: LoggedInDemoScenario? by mutableStateOf(null)
        private set
    var model: LoggedInTabsModel? by mutableStateOf(null)
        private set
    var lastEvent: String by mutableStateOf("없음")
        private set

    private var picked: Set<Int> = emptySet()

    fun launch(scenario: LoggedInDemoScenario) {
        val (initialTab, mode, itemCount) = when (scenario) {
            LoggedInDemoScenario.FULL_TABS -> Triple(LoggedInTab.TERMINAL, DemoMode.Paginated(sampleRows(25)), 25)
            LoggedInDemoScenario.ARCHIVE_WITH_ITEMS -> Triple(LoggedInTab.ARCHIVE, DemoMode.Paginated(sampleRows(25)), 25)
            LoggedInDemoScenario.ARCHIVE_SECTIONS -> Triple(LoggedInTab.ARCHIVE, DemoMode.Paginated(sampleRows(25)), 25)
            LoggedInDemoScenario.ARCHIVE_EMPTY -> Triple(LoggedInTab.ARCHIVE, DemoMode.Paginated(emptyList()), 0)
            LoggedInDemoScenario.ARCHIVE_OFFLINE_THEN_RECOVER ->
                Triple(LoggedInTab.ARCHIVE, DemoMode.FailOnce(sampleRows(6)), null)
            LoggedInDemoScenario.SETTINGS_SIGN_OUT -> Triple(LoggedInTab.SETTINGS, DemoMode.Paginated(sampleRows(6)), 6)
        }
        picked = emptySet()
        val archive = DemoArchiveRib(mode, if (scenario == LoggedInDemoScenario.ARCHIVE_SECTIONS) sampleSections else ArchiveSections())
        lateinit var created: LoggedInTabsModel
        created = LoggedInTabsModel(
            archiveActions = archive,
            settingsActions = {
                created.applySettingsState(SettingsStateValue(SettingsAccountValue("google", itemCount ?: 6), emptyList()))
            },
            sendCommand = { command -> handleCommand(created, command, itemCount) },
            initialTab = initialTab,
        )
        archive.onState = created::applyArchiveState
        created.updateTerminalContext(itemCount, emptySet())
        model = created
        activeScenario = scenario
    }

    fun stop() {
        model = null
        activeScenario = null
    }

    /** 실제 앱에서는 터미널 코어가 받는 명령을 여기서 흉내 낸다. */
    private fun handleCommand(target: LoggedInTabsModel, command: String, itemCount: Int?) {
        lastEvent = "터미널 명령: $command"
        val words = command.split(" ")
        picked = when {
            command == LoggedInTabsModel.SIGN_OUT_COMMAND -> {
                lastEvent = "로그아웃 명령 수신"
                stop()
                return
            }
            command == LoggedInTabsModel.CLEAR_PICKED_COMMAND -> emptySet()
            words.first() != "고르기" -> picked
            words.size == 3 && words[1] == "빼기" -> picked - words[2].toInt()
            words.size == 2 -> words[1].toIntOrNull()?.let { picked + it } ?: picked
            else -> picked
        }
        target.updateTerminalContext(itemCount, picked)
    }
}

private sealed interface DemoMode {
    data class Paginated(val rows: List<ArchiveItemRow>) : DemoMode
    data class FailOnce(val rows: List<ArchiveItemRow>) : DemoMode
}

/** core 보관함 RIB 흉내: 열기·더 보기를 받으면 `loading` 상태를 준 뒤 잠시 후 한 쪽을 붙인다. */
private class DemoArchiveRib(private val mode: DemoMode, private var sections: ArchiveSections) : ArchiveActions {
    var onState: (ArchiveStateValue?) -> Unit = {}
    private val main = Handler(Looper.getMainLooper())
    private var shown: List<ArchiveItemRow> = emptyList()
    private var attempt = 0

    private val rows: List<ArchiveItemRow>
        get() = when (mode) {
            is DemoMode.Paginated -> mode.rows
            is DemoMode.FailOnce -> mode.rows
        }

    override fun open() = load(from = 0)

    override fun more() = load(from = shown.size)

    override fun select(filter: ArchiveFilterValue) {
        sections = sections.copy(filter = filter)
        open()
    }

    override fun selectPeriod(period: String?) {
        sections = sections.copy(period = period)
        open()
    }

    private fun load(from: Int) {
        attempt += 1
        if (from == 0) shown = emptyList()
        emit(ArchiveLoadStatus.LOADING)
        main.postDelayed({
            if (mode is DemoMode.FailOnce && attempt == 1) {
                emit(ArchiveLoadStatus.ERROR)
            } else {
                shown = shown + rows.drop(from).take(PAGE_SIZE)
                emit(ArchiveLoadStatus.IDLE)
            }
        }, DELAY_MILLIS)
    }

    private fun emit(status: ArchiveLoadStatus) {
        onState(ArchiveStateValue(shown, hasMore = shown.size < rows.size, status = status, sections = sections))
    }

    private companion object {
        const val PAGE_SIZE = 20
        const val DELAY_MILLIS = 250L
    }
}

/** iOS 예제의 `sampleItems`를 core `ItemRowText` 규칙으로 만든 행 값으로 옮긴 것. */
private fun sampleRows(count: Int): List<ArchiveItemRow> {
    val base = listOf(
        ArchiveItemRow(132, "Swift 6 동시성 마이그레이션 노트", "swift.org · 2026-11-27 15:00", "· 요약 생성 중", false, emptyList()),
        ArchiveItemRow(131, "결제위젯 연동 가이드", "tosspayments · 2026-11-26 14:03", "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리", false, listOf("결제", "sdk", "가이드")),
        ArchiveItemRow(118, "결제 실패 화면 모음.png", "이미지 · 2026-11-25 18:20", "카드 한도 초과·네트워크 오류 토스트 비교", false, listOf("결제", "에러")),
        ArchiveItemRow(99, "발표 데모에서 보여 줄 핵심 시나리오 메모", "2026-11-24 21:15", "담기 → 찾기 → 고르기 → 넘기기 흐름 점검", false, listOf("발표", "메모")),
        ArchiveItemRow(64, "결제 UX 스레드 모음", "threads.net · 2026-11-20 10:10", "! 본문 못 가져옴 → 고치기 64", true, listOf("결제")),
        ArchiveItemRow(42, "2026-아키텍처-회고.pdf", "PDF · 2026-11-18 17:00", "! 요약 못 만듦  제목·출처만 넘김", true, listOf("아키텍처")),
    )
    if (count <= base.size) return base.take(count)
    val extra = (base.size until count).map { offset ->
        val number = maxOf(1, 40 - (offset - base.size))
        ArchiveItemRow(
            number = number,
            title = "참고 자료 #$number",
            meta = "docs.example.com · 2026-11-10 12:00",
            summary = "보관함 페이지네이션 확인용 샘플 요약입니다.",
            summaryIsWarning = false,
            tags = listOf("샘플", "보관함"),
        )
    }
    return base + extra
}

class LoggedInDemoActivity : ComponentActivity() {
    private val viewModel: LoggedInDemoViewModel by lazy {
        ViewModelProvider(this)[LoggedInDemoViewModel::class.java]
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            Box(modifier = Modifier.fillMaxSize().background(SurfaceColor)) {
                val model = viewModel.model
                if (model == null) {
                    ScenarioListScreen(lastEvent = viewModel.lastEvent, onSelect = viewModel::launch)
                } else {
                    BackHandler { viewModel.stop() }
                    LoggedInTabsScreen(
                        model = model,
                        archiveDetailContent = { number -> DemoDetailPlaceholder(number) },
                    ) { DemoTerminalPlaceholder() }
                    // 머리 줄 오른쪽의 상태(`자료 N`)를 가리지 않도록 가운데에 둔다.
                    CloseButton(
                        onClick = viewModel::stop,
                        modifier = Modifier.align(Alignment.TopCenter),
                    )
                }
            }
        }
    }
}

@Composable
private fun DemoTerminalPlaceholder() {
    Column(
        modifier = Modifier.fillMaxSize().statusBarsPadding().padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        MonoLabel("터미널", InkColor, bold = true)
        MonoLabel("· 터미널 탭은 :feature:terminal:demo에서 확인합니다", InkMutedColor)
    }
}

/** 데모에는 터미널이 없어 자세히 보기 내용 대신 자리만 보인다. 실제 앱은 터미널의 `itemDetail` 줄을 그린다. */
@Composable
private fun DemoDetailPlaceholder(number: Int) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        MonoLabel("열기 $number", InkColor, bold = true)
        MonoLabel("· 실제 앱은 터미널의 자세히 보기 줄을 여기에 그린다", InkMutedColor)
    }
}

@Composable
private fun CloseButton(onClick: () -> Unit, modifier: Modifier = Modifier) {
    Box(
        modifier = modifier
            .statusBarsPadding()
            .padding(top = 8.dp, end = 12.dp)
            .background(SurfaceRaisedColor, RoundedCornerShape(999.dp))
            .border(1.dp, LineColor, RoundedCornerShape(999.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp)
            .testTag("closeScenarioButton"),
    ) {
        MonoLabel("닫기", CommandColor, bold = true)
    }
}

@Composable
private fun ScenarioListScreen(lastEvent: String, onSelect: (LoggedInDemoScenario) -> Unit) {
    LazyColumn(
        modifier = Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        item { MonoLabel("그렙 — LoggedIn Scenarios", InkColor, bold = true) }
        items(LoggedInDemoScenario.entries) { scenario ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 48.dp)
                    .background(SurfaceRaisedColor, RoundedCornerShape(8.dp))
                    .border(1.dp, LineColor, RoundedCornerShape(8.dp))
                    .clickable { onSelect(scenario) }
                    .padding(horizontal = 14.dp, vertical = 12.dp)
                    .testTag("scenario_${scenario.name.lowercase()}"),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                MonoLabel(scenario.label, InkColor, modifier = Modifier.weight(1f))
                MonoLabel("→", CommandColor, bold = true)
            }
        }
        item {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(SurfaceRaisedColor, RoundedCornerShape(8.dp))
                    .border(1.dp, LineColor, RoundedCornerShape(8.dp))
                    .padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                MonoLabel("마지막 이벤트", InkMutedColor, bold = true)
                MonoLabel(lastEvent, PromptColor, modifier = Modifier.testTag("exampleEvent"))
            }
        }
    }
}

@Composable
private fun MonoLabel(text: String, color: Color, modifier: Modifier = Modifier, bold: Boolean = false) {
    Text(
        text = text,
        color = color,
        fontFamily = FontFamily.Monospace,
        fontSize = 14.sp,
        fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal,
        modifier = modifier,
    )
}

private val SurfaceColor = Color(0xFF14171C)
private val SurfaceRaisedColor = Color(0xFF1C2027)
private val LineColor = Color(0xFF2E343D)
private val InkColor = Color(0xFFE7E9EC)
private val InkMutedColor = Color(0xFF99A2AD)
private val PromptColor = Color(0xFF7FE0A3)
private val CommandColor = Color(0xFF86C8FF)

/** core `ArchiveState`의 구역 값 흉내(묶음 0건 포함, 0건 저장한 찾기는 core·뷰가 뺀다). */
private val sampleSections = ArchiveSections(
    groups = listOf(
        ArchiveAutoGroupEntry("format", "link", 18),
        ArchiveAutoGroupEntry("format", "image", 4),
        ArchiveAutoGroupEntry("source", "direct", 3),
        ArchiveAutoGroupEntry("date", "week", 6),
        ArchiveAutoGroupEntry("tag", "결제", 9),
    ),
    bundles = listOf(ArchiveNamedCount("발표", 3), ArchiveNamedCount("빈 묶음", 0)),
    savedSearches = listOf(ArchiveNamedCount("결제", 5), ArchiveNamedCount("쿠버네티스", 0)),
)
