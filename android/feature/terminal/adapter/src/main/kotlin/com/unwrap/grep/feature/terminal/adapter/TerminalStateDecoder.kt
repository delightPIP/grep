package com.unwrap.grep.feature.terminal.adapter

import com.unwrap.grep.feature.terminal.ui.TerminalBlockUi
import com.unwrap.grep.feature.terminal.ui.TerminalConfirmUi
import com.unwrap.grep.feature.terminal.ui.TerminalChoiceUi
import com.unwrap.grep.feature.terminal.ui.TerminalEntryUi
import com.unwrap.grep.feature.terminal.ui.TerminalFormat
import com.unwrap.grep.feature.terminal.ui.TerminalMoleAction
import com.unwrap.grep.feature.terminal.ui.TerminalMoleCue
import com.unwrap.grep.feature.terminal.ui.TerminalReviseUi
import com.unwrap.grep.feature.terminal.ui.TerminalTone
import com.unwrap.grep.feature.terminal.ui.TerminalUiState
import com.unwrap.grep.core.withoutNulls
import com.unwrap.grep.generated.TerminalViewState
import org.json.JSONArray
import org.json.JSONObject

/** 터미널 채널 화면의 상태를 순수 뷰 상태로 바꾼다. 첫 상태가 오기 전이면 빈 상태. */
internal fun decodeTerminalState(state: TerminalViewState?): TerminalUiState =
    state?.toJson()?.withoutNulls()?.let(::decodeTerminalState) ?: TerminalUiState()

/**
 * core 화면 계약 JSON(생성 모델의 `toJson()`과 같은 모양) 문자열을 순수 뷰 상태(`TerminalUiState`)로 변환한다.
 * 문구 원본은 `docs/policies/` 및 iOS `TerminalStateMapper` 기준을 따른다.
 * shortcut: 줄 문구는 JSON 칸을 읽어 만든다(채널 이전의 디코더를 그대로 쓴다). 생성 타입의 칸을 바로 읽게 바꾸는 것은
 * 디코더를 다시 손볼 때 한다. 두 모양이 같다는 것은 Swift `TerminalEncoderFeatureTests`가 확인한다.
 */
internal fun decodeTerminalState(jsonString: String): TerminalUiState {
    if (jsonString.isBlank()) return TerminalUiState()
    val root = runCatching { JSONObject(jsonString) }.getOrNull() ?: return TerminalUiState()
    return decodeTerminalState(root)
}

private fun decodeTerminalState(root: JSONObject): TerminalUiState {
    val limits = TerminalLimits.from(root.optJSONObject("limits")) ?: return TerminalUiState()

    val itemCount = if (root.has("itemCount") && !root.isNull("itemCount")) root.optInt("itemCount") else null
    val input = root.optString("input", "")
    val processingCount = root.optInt("processingCount", 0)
    val isOffline = root.optBoolean("isOffline", false)
    val selection = decodeItemRefs(root.optJSONArray("selection"))
    val pickedNumbers = selection.map { it.number }.toSet()

    val rawLines = root.optJSONArray("lines") ?: JSONArray()
    val blocks = mutableListOf<MutableBlock>()
    var lastPromptTitle: String? = null
    var lastLine: JSONObject? = null

    for (i in 0 until rawLines.length()) {
        val line = rawLines.optJSONObject(i) ?: continue
        lastLine = line
        val kind = line.optString("kind")
        if (kind == "prompt") {
            val promptText = line.optString("text", "")
            val firstWord = promptText.trim().split(Regex("\\s+")).firstOrNull().orEmpty()
            if (firstWord.isNotEmpty()) lastPromptTitle = firstWord
            blocks += MutableBlock(id = "block_${blocks.size}_$i", prompt = promptText)
            continue
        }
        val current = blocks.lastOrNull() ?: MutableBlock(id = "block_0", prompt = null).also { blocks += it }
        if (kind == "unknownCommand") {
            current.failed = true
        }
        if (kind == "searchSaved") current.hasSearchSaved = true
        current.entries += decodeLineEntries(line, pickedNumbers, limits, current.hasSearchSaved)
    }

    return TerminalUiState(
        windowTitle = lastPromptTitle ?: "처음",
        statusText = TerminalFormat.statusText(
            itemCount = itemCount,
            selectionCount = selection.size,
            processingCount = processingCount,
            isOffline = isOffline,
        ),
        isOffline = isOffline,
        itemCount = itemCount,
        input = input,
        selection = selection,
        blocks = blocks.map { TerminalBlockUi(it.id, it.prompt, it.failed, it.entries) },
        openedDetail = root.optJSONObject("openedDetail")?.let { decodeItemDetail(it, pickedNumbers) },
        mole = decodeMole(root.optJSONObject("mole")),
        revising = root.optJSONObject("revising")?.let {
            TerminalReviseUi(number = it.optInt("number"), title = it.optString("title"), summary = it.optString("summary"))
        },
        // 마지막 줄이 버리기 확인이면 core가 실행 낱말을 기다리는 중이다(COM-007).
        dropConfirmTotal = lastLine?.takeIf { it.optString("kind") == "dropConfirm" }?.optInt("total"),
        pendingConfirm = lastLine?.let { pendingConfirm(it, pickedNumbers, limits) },
    )
}

/** core `Mole`(`{"action","seq"}`). 없거나 모르는 동작이면 null. */
private fun decodeMole(mole: JSONObject?): TerminalMoleCue? {
    if (mole == null || !mole.has("seq")) return null
    val action = when (mole.optString("action")) {
        "seek" -> TerminalMoleAction.SEEK
        "save" -> TerminalMoleAction.SAVE
        "handoff" -> TerminalMoleAction.HANDOFF
        "error" -> TerminalMoleAction.ERROR
        else -> return null
    }
    return TerminalMoleCue(action, mole.optInt("seq"))
}

private class MutableBlock(
    val id: String,
    val prompt: String?,
    var failed: Boolean = false,
    /** 같은 블록에 찾아두기 결과가 있다. 뒤따르는 찾기 결과는 이미 찾아둔 검색어다(웹 `savedInBlock`). */
    var hasSearchSaved: Boolean = false,
    val entries: MutableList<TerminalEntryUi> = mutableListOf(),
)

/**
 * ARC-005 규칙 10. 담기 줄 아래 `· 요약 생성 중` 자리에 처리 결과를 둔다.
 * 끝나면 흐린 한 줄 요약, 본문을 못 가져오거나 실패하면 그 문구다. 보일 것이 없으면 null.
 */
private fun savedResultLine(item: JSONObject): TerminalEntryUi.TextLine? {
    fun text(key: String) = item.optString(key).takeIf { item.has(key) && !item.isNull(key) && it.isNotEmpty() }
    return when (item.optString("status")) {
        "received", "processing" -> TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "요약 생성 중")
        "failed" -> TerminalEntryUi.TextLine(TerminalTone.WARN, "!", "요약 못 만듦  제목·출처만 넘김")
        "blocked" -> blockedReasonLabel(text("blockedReason"))?.let { reason ->
            // 파일 이유(COM-004)에는 `제목·링크만 저장`을 붙이지 않는다.
            val tail = if (item.optString("kind") == "link") "  제목·링크만 저장" else ""
            TerminalEntryUi.TextLine(TerminalTone.WARN, "!", "본문 못 가져옴: $reason$tail")
        }
        else -> text("listSummary")?.let { summary ->
            val partial = text("partialNote")
            TerminalEntryUi.TextLine(TerminalTone.MUTED, "", if (partial != null) "$summary ($partial)" else summary)
        }
    }
}

private fun decodeLineEntries(
    line: JSONObject,
    pickedNumbers: Set<Int>,
    limits: TerminalLimits,
    savedInBlock: Boolean,
): List<TerminalEntryUi> {
    return when (line.optString("kind")) {
        "unknownCommand" -> unknownCommandEntries(line)
        "missingArgument" -> {
            val message = when (line.optString("command")) {
                "keep" -> "저장할 것 없음  예: 담기 https://…"
                "seek" -> "검색어 없음  예: 찾기 결제"
                // #154 `고르기 빼기`를 번호 없이 치면 빼기 예시.
                "pick" -> if (line.optString("sub") == "unpick") "번호 없음  예: 고르기 빼기 131" else "번호 없음  예: 고르기 131"
                // ARC-011·ARC-012 사용자 문구.
                "peek" -> "번호 없음  예: 열기 131"
                "gather" -> "검색어 없음  예: 찾아두기 텀블러 캠페인"
                // ARC-001 사용자 문구 `번호 없음  예: <명령> 131`.
                "drop", "revive", "revise" -> "번호 없음  예: ${commandLabel(line.optString("command"))} 131"
                // 묶음에서 번호가 빠지는 경우는 `묶음 <이름> 빼기`뿐이다(ARC-003 규칙 7).
                "pack" -> "번호 없음  예: 묶음 <이름> 빼기 131"
                // commands 6절 "빠진 인자". 넘기기는 고른 자료가 없을 때, 연결은 `끊기` 뒤에 번호가 없을 때, 설명은 명령 이름이 없을 때다.
                "handoff" -> "선택한 자료 없음  예: 고르기 131"
                "plug" -> "번호 없음  예: 연결 끊기 1"
                "about" -> "명령 없음  예: 설명 찾기"
                else -> return emptyList()
            }
            // 시점만 친 `찾기 오늘`이면 대신 쓸 `최근 오늘`을 칩으로 덧붙인다(commands 3절).
            val suggestion = line.optString("suggestion").takeIf { line.has("suggestion") && !line.isNull("suggestion") && it.isNotEmpty() }
            listOfNotNull(
                TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", message),
                suggestion?.let { TerminalEntryUi.ChipLine(prefix = "→ ", chips = listOf(chip(it))) },
            )
        }
        "missingTag" -> listOf(
            TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "태그 없음  예: 찾기 #결제"),
        )
        "saved" -> {
            val item = line.optJSONObject("item") ?: return emptyList()
            val kind = item.optString("kind")
            val title = item.optString("title")
            val source = item.optString("source").takeIf { item.has("source") && !item.isNull("source") && it.isNotEmpty() }
            val mainText = when {
                kind == "text" -> "저장됨 (글)  ${TerminalFormat.formatTextTitle(title)}"
                source != null -> "저장됨  $title ($source)"
                else -> "저장됨  $title"
            }
            listOfNotNull(TerminalEntryUi.TextLine(TerminalTone.OK, "✓", mainText), savedResultLine(item))
        }
        "alreadySaved" -> {
            val itemObj = line.optJSONObject("item") ?: return emptyList()
            val item = decodeItemRow(itemObj, pickedNumbers)
            listOf(
                TerminalEntryUi.TextLine(
                    TerminalTone.WARN,
                    "!",
                    "이미 저장됨 → ${item.number}번 (새로 만들지 않음)",
                ),
                TerminalEntryUi.ItemRow(item),
                TerminalEntryUi.CommandHint(
                    prefix = "→ ",
                    command = "고르기 ${item.number}",
                    submitImmediately = true,
                ),
            )
        }
        "inTrash" -> {
            val number = line.optInt("number")
            listOf(
                TerminalEntryUi.TextLine(
                    TerminalTone.WARN,
                    "!",
                    "휴지통에 있음 → ${number}번. 되살리기 $number",
                ),
            )
        }
        "saveFailed" -> {
            // 코어 화면 계약(ADR-0018): reason·recovery는 kind를 가진 객체다.
            val reasonObject = line.optJSONObject("reason") ?: JSONObject()
            val recoveryObject = line.optJSONObject("recovery") ?: JSONObject()
            val failure = reasonObject.optString("kind")
            val recovery = recoveryObject.optString("kind")
            val fileName = reasonObject.optNullableString("fileName") ?: recoveryObject.optString("name")
            val fileExt = reasonObject.optString("fileExtension")
            val bytes = reasonObject.optInt("bytes", 0)
            val failureText = when (failure) {
                "disconnected" -> "연결 끊김"
                "timedOut" -> "응답 없음"
                "serverError" -> "서버 오류"
                "unsupportedFormat" -> "받지 않는 형식 (.$fileExt)"
                "tooLarge" -> "${limits.uploadMaxMegabytes}MB 넘음 ($fileName · ${TerminalFormat.formatMegabytes(bytes)})"
                "textTooLarge" -> "${reasonObject.optInt("limitMegabytes")}MB 넘음 (글 · ${TerminalFormat.formatMegabytes(bytes)})"
                "unreadable" -> "읽지 못함"
                else -> "오류"
            }
            val isNetworkFailure = failure == "disconnected" || failure == "timedOut" || failure == "serverError"
            // 읽지 못한 파일은 이유에 무엇인지가 없어 이름을 붙인다(DSK-002).
            val showsFileName = isNetworkFailure || failure == "unreadable"
            val recoverySuffix = when (recovery) {
                "inputKept" -> "  입력은 남겨 둠"
                "file" -> if (showsFileName && fileName.isNotEmpty()) " ($fileName)" else ""
                else -> ""
            }
            buildList {
                add(TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "저장 안 됨: $failureText$recoverySuffix"))
                if (recovery == "retry") {
                    val retry = recoveryObject.optString("command")
                    if (retry.isNotEmpty()) {
                        add(TerminalEntryUi.CommandHint(prefix = "→ 다시: ", command = retry, submitImmediately = true))
                    }
                }
            }
        }
        "recentList" -> recentListEntries(line, pickedNumbers)
        "searchResult" -> searchResultEntries(line, pickedNumbers, savedInBlock)
        "noResults" -> noResultsEntries(line, pickedNumbers)
        "picked" -> {
            val refs = decodeItemRefs(line.optJSONArray("items"))
            val titles = refs.joinToString(" · ") { it.title }
            listOf(
                TerminalEntryUi.TextLine(TerminalTone.OK, "✓", "선택 ${refs.size}건  $titles"),
                TerminalEntryUi.CommandHint(
                    prefix = "→ ",
                    command = "넘기기",
                    submitImmediately = true,
                    alternative = TerminalEntryUi.HintAlternative(joiner = " 또는 ", label = "묶음 <이름>", prefill = "묶음 "),
                ),
            )
        }
        "notFound" -> {
            val arr = line.optJSONArray("numbers") ?: JSONArray()
            val nums = (0 until arr.length()).map { arr.optInt(it) }.joinToString(", ")
            listOf(TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "없는 번호: $nums"))
        }
        "invalidNumber" -> {
            val input = line.optString("input", "")
            listOf(TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "잘못된 번호: $input  예: 고르기 131 140"))
        }
        "handedOff" -> {
            val handoff = line.optJSONObject("result") ?: return emptyList()
            val items = decodeItemRefs(handoff.optJSONArray("items"))
            val charCount = TerminalFormat.formatCount(handoff.optInt("charCount", 0))
            val missing = handoff.optInt("missingSummaryCount", 0)
            val text = handoff.optString("text", "")
            listOf(
                TerminalEntryUi.HandedOff(
                    summaryLine = "복사됨  ${items.size}건 · ${charCount}자 (제목·출처·저장 시각·요약)",
                    items = items,
                    missingSummaryCount = missing,
                    previewText = text,
                    removedCount = handoff.optInt("removedCount", 0),
                ),
            )
        }
        "handoffFailed" -> {
            val failure = line.optString("reason")
            val reason = commandFailureLabel(failure)
            val preview = line.optString("preview").takeIf { line.has("preview") && !line.isNull("preview") && it.isNotEmpty() }
            listOf(
                TerminalEntryUi.HandoffFailed(
                    errorLine = "복사 안 됨: $reason  선택은 남겨 둠",
                    isClipboardDenied = failure == "clipboardDenied",
                    previewText = preview,
                ),
            )
        }
        "commandFailed" -> {
            val cmdLabel = commandLabel(line.optString("command"))
            val reason = commandFailureLabel(line.optString("reason"))
            val retry = line.optString("retry")
            buildList {
                add(TerminalEntryUi.TextLine(TerminalTone.ERROR, "✗", "$cmdLabel 안 됨: $reason"))
                if (retry.isNotEmpty()) {
                    add(TerminalEntryUi.CommandHint(prefix = "→ 다시: ", command = retry, submitImmediately = true))
                }
            }
        }
        "handoffConfirm" -> {
            val total = line.optInt("total", 0)
            val choices = buildList {
                val first = limits.handoffFirstPage
                if (total > first) add(TerminalChoiceUi(command = "앞$first", label = "앞 ${first}건만"))
                add(TerminalChoiceUi(command = "전부", label = "${total}건 전부"))
                // 낱말 `취소`를 보내면 core가 취소 뒤 그 낱말을 명령으로 실행한다. 빈 입력이면 `· 취소됨`만 남는다(COM-007 규칙 5·6).
                add(TerminalChoiceUi(command = "취소", label = "그 외 입력", input = ""))
            }
            listOf(
                TerminalEntryUi.HandoffConfirm(
                    warningLine = "${total}건: 바로 복사 안 함 (${limits.handoffInstant}건 초과)",
                    choices = choices,
                ),
            )
        }
        "cancelled" -> listOf(TerminalEntryUi.TextLine(TerminalTone.MUTED, "·", "취소됨"))
        "welcome" -> listOf(TerminalEntryUi.Welcome)
        "guide" -> listOf(
            TerminalEntryUi.Guide(
                header = "저장: 링크·글 붙여 넣기, 파일 끌어다 놓기. 명령: 한글·영문 같음",
                rows = TerminalFormat.guideRows,
                exampleCommand = "찾기 결제 | 넘기기",
            ),
        )
        "about" -> {
            val cmd = line.optString("command")
            listOf(
                TerminalEntryUi.TextLine(
                    tone = TerminalTone.INFO,
                    symbol = "·",
                    emphasis = commandLabel(cmd),
                    tail = "  ${aboutDescription(cmd)}",
                ),
            )
        }
        "reconnected" -> listOf(TerminalEntryUi.TextLine(TerminalTone.OK, "✓", "연결됨"))
        else -> decodeFeatureLine(line, pickedNumbers, limits) ?: emptyList()
    }
}

/** 넘기기 확인(낱말 버튼이 따로 있음)을 뺀 확인 질문 줄 종류. */
private val ConfirmKinds = setOf(
    "dropConfirm", "binEmptyConfirm", "signOutEverywhereConfirm", "bundleDeleteConfirm", "savedSearchDeleteConfirm", "disconnectConfirm",
)

/**
 * 마지막 줄이 확인 질문이면 그 질문과 실행 낱말. 문구는 터미널 줄과 같은 것을 쓴다(`TerminalFeatureLineDecoder`의 `confirm`).
 */
private fun pendingConfirm(line: JSONObject, pickedNumbers: Set<Int>, limits: TerminalLimits): TerminalConfirmUi? {
    if (line.optString("kind") !in ConfirmKinds) return null
    val entries = decodeFeatureLine(line, pickedNumbers, limits) ?: return null
    val question = entries.filterIsInstance<TerminalEntryUi.TextLine>().firstOrNull()?.emphasis ?: return null
    val word = entries.filterIsInstance<TerminalEntryUi.ChipLine>().firstOrNull()?.chips?.firstOrNull()?.command ?: return null
    return TerminalConfirmUi(question, word)
}
