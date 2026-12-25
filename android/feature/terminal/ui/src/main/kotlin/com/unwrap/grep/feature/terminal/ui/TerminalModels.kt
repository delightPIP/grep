package com.unwrap.grep.feature.terminal.ui

import java.text.NumberFormat
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

enum class TerminalTone {
    OK,
    WARN,
    ERROR,
    MUTED,
    INFO,
}

data class TerminalItemRefUi(
    val number: Int,
    val title: String,
    /** 선택 줄의 `<종류 낱말> <번호>`(ARC-003 규칙 14, #179). 예: `PDF 25`, `글 12`, `example.com 3`. */
    val tag: String = "$number",
)

data class TerminalItemRowUi(
    val number: Int,
    val title: String,
    val meta: String,
    val summary: String?,
    val summaryIsWarning: Boolean,
    val matchLabel: String?,
    val tags: List<String>,
    val isPicked: Boolean,
)

/** [command]는 버튼에 보이는 낱말, [input]은 눌렀을 때 터미널에 보내는 입력이다. */
data class TerminalChoiceUi(
    val command: String,
    val label: String,
    val input: String = command,
)

data class TerminalGuideRowUi(
    val korean: String,
    val english: String,
    val description: String,
)

/**
 * 누르는 명령 칩. 명령이 빈칸으로 끝나면(`고르기 `) 입력줄에 채우고, 아니면 바로 실행한다(MOB-002).
 * `stagesOnly`면 늘 입력줄에 찍기만 한다(오타 제안: 엔터로 실행하는 것은 core가 맡는다).
 */
data class TerminalChipUi(
    val label: String,
    val command: String,
    val stagesOnly: Boolean = false,
) {
    val submitsImmediately: Boolean get() = !stagesOnly && !command.endsWith(" ")
}

/** `고치기 <번호>` 편집 칸(core `Revising`, commands 3절 고치기). */
data class TerminalReviseUi(
    val number: Int,
    val title: String,
    val summary: String,
)

/** 자세히 보기 한 줄: 이름표 칸과 값 칸(ARC-011 규칙 6). 값 대신 칩이나 링크를 둘 수 있다. */
data class TerminalDetailRowUi(
    val label: String,
    val value: String,
    val isWarning: Boolean = false,
    val isMuted: Boolean = false,
    val chips: List<TerminalChipUi> = emptyList(),
    val linkUrl: String? = null,
)

sealed interface TerminalEntryUi {
    /** 기호 없는 줄(웹 `Plain`). `dim`이면 흐리게. */
    data class PlainLine(
        val text: String,
        val dim: Boolean = false,
    ) : TerminalEntryUi

    /** `prefix [칩] separator [칩] suffix` 한 줄. `tone`이 있으면 앞에 그 기호를 단다. */
    data class ChipLine(
        val prefix: String,
        val chips: List<TerminalChipUi>,
        val separator: String = " 또는 ",
        val suffix: String = "",
        val tone: TerminalTone? = null,
    ) : TerminalEntryUi

    /** `열기 <번호>` 자세히 보기(ARC-011). */
    data class ItemDetail(
        val number: Int,
        val title: String,
        val isPicked: Boolean,
        val rows: List<TerminalDetailRowUi>,
        /** 본문 머리(`(이미지에서 읽음) 1,234자 (앞 5쪽만)`). 본문이 없으면 null. */
        val bodyHead: String?,
        val body: String?,
        /** 글 자료는 본문이 곧 원본이라 펼쳐 둔다. */
        val bodyExpandedInitially: Boolean,
        /** `· 본문 없음: <이유>`. 본문이 있거나 이유가 없으면 null. */
        val noBodyReason: String?,
        val originalUrl: String?,
        val actions: List<TerminalChipUi>,
        /** 원본 미리보기(ARC-011 규칙 9). 링크·글이면 null. */
        val preview: TerminalOriginalPreview? = null,
    ) : TerminalEntryUi

    data class TextLine(
        val tone: TerminalTone,
        val symbol: String,
        val emphasis: String,
        val tail: String = "",
    ) : TerminalEntryUi

    data class ItemList(
        val header: String?,
        val items: List<TerminalItemRowUi>,
        val hasMore: Boolean,
    ) : TerminalEntryUi

    data class ItemRow(
        val item: TerminalItemRowUi,
    ) : TerminalEntryUi

    data class CommandHint(
        val prefix: String,
        val command: String,
        val suffix: String = "",
        val submitImmediately: Boolean = false,
        /** 같은 줄의 다른 명령(`→ 넘기기 또는 묶음 <이름>`의 `묶음`). 따로 눌리고 입력줄에 찍는다. */
        val alternative: HintAlternative? = null,
    ) : TerminalEntryUi

    data class HintAlternative(val joiner: String, val label: String, val prefill: String)

    data class HandedOff(
        val summaryLine: String,
        val items: List<TerminalItemRefUi>,
        val missingSummaryCount: Int,
        val previewText: String,
        /** 넘길 때 이미 지워져 빠진 자료 수(ARC-003 규칙 10). */
        val removedCount: Int = 0,
    ) : TerminalEntryUi

    data class HandoffFailed(
        val errorLine: String,
        val isClipboardDenied: Boolean,
        val previewText: String?,
    ) : TerminalEntryUi

    data class HandoffConfirm(
        val warningLine: String,
        val choices: List<TerminalChoiceUi>,
    ) : TerminalEntryUi

    data object Welcome : TerminalEntryUi

    /** ARC-010: 샘플 저장 실패 줄과 `샘플` 재시도 칩(U4-B-04·U10-B-05). */
    data object SamplesFailed : TerminalEntryUi

    data class Guide(
        val header: String,
        val rows: List<TerminalGuideRowUi>,
        val exampleCommand: String,
    ) : TerminalEntryUi
}

/** core `Mole.Action`: 두더지 동작을 부르는 줄의 종류(#234). */
enum class TerminalMoleAction {
    /** 찾기 결과·0건이 찍혔다. */
    SEEK,

    /** 새 저장이 찍혔다. */
    SAVE,

    /** 복사에 성공했다. */
    HANDOFF,

    /** `✗` 줄이 찍혔다. */
    ERROR,
}

/** core `Mole`과 같은 모양의 두더지 동작. `seq`가 바뀌면 같은 동작도 다시 튼다. */
data class TerminalMoleCue(
    val action: TerminalMoleAction,
    val seq: Int,
)

/** 확인 질문(COM-007). 낱말 버튼은 `word`를 친 것과 같고 `취소`는 다른 입력과 같다(MOB-002 규칙 4). */
data class TerminalConfirmUi(
    val question: String,
    val word: String,
)

data class TerminalBlockUi(
    val id: String,
    val prompt: String?,
    val failed: Boolean,
    val entries: List<TerminalEntryUi>,
)

data class TerminalUiState(
    val windowTitle: String = "처음",
    val statusText: String = "자료 · 선택 0",
    val isOffline: Boolean = false,
    /** 자료 전체 수. 아직 모르면 null. 보관함 머리 줄(`자료 N`)이 함께 쓴다. */
    val itemCount: Int? = null,
    val input: String = "",
    val selection: List<TerminalItemRefUi> = emptyList(),
    val blocks: List<TerminalBlockUi> = emptyList(),
    /**
     * core가 마지막으로 연 자료의 자세히 보기. 처리 중이면 끝날 때까지 새로 온다(ARC-011 규칙 9).
     * 출력 블록의 자세히 보기는 연 때 모습 그대로라, 보관함의 자세히 보기 칸은 이 값을 먼저 본다.
     */
    val openedDetail: TerminalEntryUi.ItemDetail? = null,
    /** 땅굴 두더지에 틀 동작(#234). core가 아직 정하지 않았으면 null. */
    val mole: TerminalMoleCue? = null,
    /** 열린 `고치기` 편집 칸. 없으면 null. */
    val revising: TerminalReviseUi? = null,
    /** core가 2건 이상 버리기 확인을 기다리면 그 건수(시안 M9 확인 시트). 아니면 null. */
    val dropConfirmTotal: Int? = null,
    /** core가 확인 질문의 실행 낱말을 기다리면 그 질문(MOB-002 규칙 4 확인 시트). 아니면 null. */
    val pendingConfirm: TerminalConfirmUi? = null,
) {
    /** 출력 맨 위에 터미널 머리를 둘지(COM-009 규칙 5, 웹 `TerminalIntro`). 0건 첫 화면(`welcome` 줄)일 때만 뺀다. */
    val showsIntro: Boolean
        get() = blocks.firstOrNull()?.entries?.firstOrNull() != TerminalEntryUi.Welcome

    /** 머리의 `자료 N건`. 건수를 아직 모르면 null이고 그 줄을 뺀다. */
    val itemCountLine: String?
        get() = itemCount?.let { "자료 ${TerminalFormat.formatCount(it)}건" }
}

object TerminalFormat {
    private val seoulZone: ZoneId = ZoneId.of("Asia/Seoul")
    private val savedAtFormatter: DateTimeFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")

    /** 상태줄 문구(COM-010): `자료 N · 선택 M [· 요약 생성 중 K] [· 연결 끊김]` */
    fun statusText(
        itemCount: Int?,
        selectionCount: Int,
        processingCount: Int,
        isOffline: Boolean,
    ): String {
        val parts = mutableListOf<String>()
        parts += if (itemCount != null) "자료 $itemCount" else "자료"
        parts += "선택 $selectionCount"
        if (processingCount > 0) parts += "요약 생성 중 $processingCount"
        if (isOffline) parts += "연결 끊김"
        return parts.joinToString(" · ")
    }

    /** ISO-8601 시각을 한국 시간 `yyyy-MM-dd HH:mm`으로 바꾼다. 파싱 실패 시 원문을 돌려준다. */
    fun formatSavedAt(raw: String): String = runCatching {
        Instant.parse(raw).atZone(seoulZone).format(savedAtFormatter)
    }.getOrDefault(raw)

    /** 바이트 크기를 `24MB` 또는 `21.5MB`로 바꾼다. 올림(ceil, U8-A-09). */
    fun formatMegabytes(bytes: Int): String {
        val mb = bytes.toDouble() / (1024.0 * 1024.0)
        val rounded = kotlin.math.ceil(mb * 10.0) / 10.0
        return if (rounded % 1.0 == 0.0) {
            "${rounded.toInt()}MB"
        } else {
            String.format(Locale.US, "%.1fMB", rounded)
        }
    }

    /** 한국어 천 단위 쉼표 숫자. */
    fun formatCount(count: Int): String = NumberFormat.getNumberInstance(Locale.KOREA).format(count)

    /** 글(text) 자료 제목: 첫 줄 최대 24자. */
    fun formatTextTitle(raw: String): String {
        val firstLine = raw.lineSequence().firstOrNull().orEmpty().trimEnd()
        return firstLine.takeCharacters(24).trimEnd()
    }

    /** `도움말` 18줄 명령 목록(commands 2절, 웹 `GUIDE_ROWS`와 같다). */
    val guideRows: List<TerminalGuideRowUi> = listOf(
        TerminalGuideRowUi("담기", "keep", "자료 저장"),
        TerminalGuideRowUi("최근", "recent", "최근 자료 목록"),
        TerminalGuideRowUi("찾기", "seek", "검색"),
        TerminalGuideRowUi("열기", "peek", "자료 자세히 보기"),
        TerminalGuideRowUi("찾아두기", "gather", "검색어 저장"),
        TerminalGuideRowUi("고르기", "pick", "번호로 선택"),
        TerminalGuideRowUi("넘기기", "handoff", "AI 도구용 글 복사"),
        TerminalGuideRowUi("묶음", "pack", "선택에 이름 붙이기"),
        TerminalGuideRowUi("고치기", "revise", "제목·요약 수정"),
        TerminalGuideRowUi("버리기", "drop", "삭제"),
        TerminalGuideRowUi("되살리기", "revive", "휴지통에서 돌리기"),
        TerminalGuideRowUi("휴지통", "bin", "휴지통 목록"),
        TerminalGuideRowUi("휴지통 비우기", "bin empty", "휴지통 영구 삭제"),
        TerminalGuideRowUi("가져오기", "bring", "북마크 파일 가져오기"),
        TerminalGuideRowUi("연결", "plug", "AI 도구 연결"),
        TerminalGuideRowUi("로그아웃", "signout", "로그아웃"),
        TerminalGuideRowUi("도움말", "guide", "명령 목록"),
        TerminalGuideRowUi("설명", "about", "명령 설명"),
    )
}

/** 자세히 보기 원본 미리보기(ARC-011 규칙 9, iOS `TerminalOriginalPreview`와 같다). 링크·글에는 두지 않는다. */
sealed interface TerminalOriginalPreview {
    /** 서버가 준 이미지 미리보기 서명 URL. */
    data class Image(val url: String) : TerminalOriginalPreview

    /** 서버에 PDF 첫 쪽 그림이 없어 원본 서명 URL을 받아 앱이 첫 쪽을 그린다. */
    data class PdfFirstPage(val url: String) : TerminalOriginalPreview
}

/** 앞에서 [limit]글자(사용자가 보는 글자 하나, 이모지·결합 문자 포함)까지. core `Character` 단위와 같다. */
private fun String.takeCharacters(limit: Int): String {
    val boundaries = java.text.BreakIterator.getCharacterInstance().also { it.setText(this) }
    var end = 0
    repeat(limit) {
        val next = boundaries.next()
        if (next == java.text.BreakIterator.DONE) return this
        end = next
    }
    return substring(0, end)
}
