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
    val url = WebUrl.find(body)?.value?.trimEnd('.', ',', ')', ']') ?: return ShareItem.Text(body)
    val rest = body.replace(url, "").trim()
    // 브라우저·SNS는 `제목\n주소`나 `제목 주소`를 넘긴다. 제목만 남으면 링크다.
    val onlyTitle = rest.isEmpty() || rest == subject?.trim() || rest.length <= LINK_TITLE_MAX
    return if (onlyTitle) ShareItem.Link(url) else ShareItem.Text(body)
}

/** 공유 줄에 보일 짧은 이름. */
fun shareItemLabel(item: ShareItem): String = when (item) {
    is ShareItem.Link -> item.url
    is ShareItem.Text -> item.text.lineSequence().first().take(LABEL_MAX)
    is ShareItem.File -> item.name
}

/** 보낸 앱이 본문(글·이미지·파일)을 넘겼는지. 링크만이면 본문은 서버가 가져온다. */
fun shareItemCarriesBody(item: ShareItem): Boolean = item !is ShareItem.Link

private const val LINK_TITLE_MAX = 80
private const val LABEL_MAX = 24
