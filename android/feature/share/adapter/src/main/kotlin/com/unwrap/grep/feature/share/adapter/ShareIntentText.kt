package com.unwrap.grep.feature.share.adapter

/** 공유 글에서 처음 나오는 http·https 주소. */
private val WebUrl = Regex("""https?://[^\s<>"']+""", RegexOption.IGNORE_CASE)

/**
 * `ACTION_SEND`의 글(`EXTRA_TEXT`)을 저장할 것으로 나눈다(ADR-AND-001 결정 1).
 * 글이 주소 하나뿐이면(앞뒤 제목 정도만 붙은 공유 포함) 링크로, 주소가 없거나 글이 길면 글로 저장한다.
 * 같은 링크 판정은 서버가 한다(COM-001).
 */
fun shareItemFromText(text: String?, subject: String? = null): ShareItem? {
    val body = text?.trim().orEmpty()
    if (body.isEmpty()) return null
    val url = WebUrl.find(body)?.value?.let(::trimUrlEnd) ?: return ShareItem.Text(body)
    val rest = body.replace(url, "").trim()
    // 브라우저·SNS는 `제목\n주소`나 `제목 주소`를 넘긴다. 제목만 남으면 링크다.
    val onlyTitle = rest.isEmpty() || rest == subject?.trim() || rest.length <= LINK_TITLE_MAX
    return if (onlyTitle) ShareItem.Link(url) else ShareItem.Text(body)
}

/**
 * 주소 뒤에 붙은 문장 부호를 뗀다. `)`·`]`는 주소 안에 짝이 없을 때만 뗀다
 * (`…/Mercury_(planet)`은 그대로, `(…/x)`의 닫는 괄호는 뗌).
 */
private fun trimUrlEnd(url: String): String {
    var end = url.length
    while (end > 0) {
        val last = url[end - 1]
        val unpaired = when (last) {
            ')' -> url.unpaired(end, '(', ')')
            ']' -> url.unpaired(end, '[', ']')
            '.', ',' -> true
            else -> false
        }
        if (!unpaired) break
        end -= 1
    }
    return url.substring(0, end)
}

private fun String.unpaired(end: Int, open: Char, close: Char): Boolean {
    val head = substring(0, end)
    return head.count { it == close } > head.count { it == open }
}

/** 공유 줄에 보일 짧은 이름. */
fun shareItemLabel(item: ShareItem): String = when (item) {
    is ShareItem.Link -> item.url
    is ShareItem.Text -> item.text.lineSequence().first().take(LABEL_MAX)
    is ShareItem.File -> item.name
}

/** 보낸 앱이 본문(글·이미지·파일)을 넘겼는지. 링크만이면 본문은 서버가 가져온다. */
fun shareItemCarriesBody(item: ShareItem): Boolean = item !is ShareItem.Link

/**
 * 보낸 앱이 알린 파일 크기가 저장 상한(COM-004 규칙 7, 임시 20MB)을 넘는지. 모르면(null) 받아 본다.
 * 넘으면 캐시에 복사하지 않고 바로 `20MB 넘음`으로 알린다.
 */
// shortcut: 상한은 서버·core도 따로 본다. 상한이 정해지면(공통 열린 질문) 이 값도 같이 바꾼다.
fun shareFileTooLarge(bytes: Long?): Boolean = bytes != null && bytes > SHARE_FILE_MAX_BYTES

private const val SHARE_FILE_MAX_BYTES = 20L * 1024 * 1024
private const val LINK_TITLE_MAX = 80
private const val LABEL_MAX = 24
