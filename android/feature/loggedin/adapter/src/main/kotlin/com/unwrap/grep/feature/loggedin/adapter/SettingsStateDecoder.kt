package com.unwrap.grep.feature.loggedin.adapter

import com.unwrap.grep.feature.loggedin.ui.SettingsConnectionRow
import org.json.JSONObject

/** core `SettingsAccount`. `authProvider`는 `google`·`github`. */
data class SettingsAccountValue(val authProvider: String, val itemCount: Int)

/** core `SettingsState`를 읽은 값. */
data class SettingsStateValue(
    val account: SettingsAccountValue?,
    val connections: List<SettingsConnectionRow>,
)

/**
 * Swift `SettingsStateEncoder`가 넘긴 core 화면 계약 JSON(`web/support/view-state.ts`의 `SettingsState`)을 읽는다.
 * 처음 열기 전(`null`)이거나 읽을 수 없으면 null.
 */
fun decodeSettingsState(json: String): SettingsStateValue? {
    val root = runCatching { JSONObject(json) }.getOrNull() ?: return null
    val account = root.optJSONObject("account")?.let {
        SettingsAccountValue(authProvider = it.optString("authProvider"), itemCount = it.optInt("itemCount"))
    }
    return SettingsStateValue(
        account = account,
        connections = root.optJSONArray("connections").objects().map {
            SettingsConnectionRow(
                number = it.optInt("number"),
                client = it.optString("client"),
                connectedAt = it.optString("connectedAt"),
                lastReadAt = it.optNullableString("lastReadAt"),
            )
        },
    )
}
