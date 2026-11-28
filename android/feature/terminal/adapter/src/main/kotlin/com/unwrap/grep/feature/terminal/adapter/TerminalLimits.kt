package com.unwrap.grep.feature.terminal.adapter

import org.json.JSONObject

/**
 * 화면 문구에 들어가는 정책 숫자. 코어 `TerminalLimits`가 상태 JSON의 `limits`로 보낸다. 직접 적지 않는다.
 */
internal data class TerminalLimits(
    val handoffInstant: Int,
    val handoffFirstPage: Int,
    val importMax: Int,
    val uploadMaxMegabytes: Int,
) {
    companion object {
        /** 칸이 하나라도 없으면 계약이 어긋난 것이라 null. */
        fun from(json: JSONObject?): TerminalLimits? {
            json ?: return null
            val keys = listOf("handoffInstant", "handoffFirstPage", "importMax", "uploadMaxMegabytes")
            if (keys.any { !json.has(it) }) return null
            return TerminalLimits(
                handoffInstant = json.getInt("handoffInstant"),
                handoffFirstPage = json.getInt("handoffFirstPage"),
                importMax = json.getInt("importMax"),
                uploadMaxMegabytes = json.getInt("uploadMaxMegabytes"),
            )
        }
    }
}
