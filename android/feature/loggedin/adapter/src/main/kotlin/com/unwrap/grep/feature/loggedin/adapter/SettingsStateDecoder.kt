package com.unwrap.grep.feature.loggedin.adapter

import com.unwrap.grep.feature.loggedin.ui.SettingsConnectionRow
import com.unwrap.grep.core.withoutNulls
import com.unwrap.grep.generated.SettingsViewState
import org.json.JSONObject

/** core `SettingsAccount`. `authProvider`는 `google`·`github`. */
data class SettingsAccountValue(val authProvider: String, val itemCount: Int)

/** core `SettingsState`를 읽은 값. */
data class SettingsStateValue(
    val account: SettingsAccountValue?,
    val connections: List<SettingsConnectionRow>,
    val hasError: Boolean = false,
)

/** 설정 채널 화면의 상태. 처음 열기 전(상태나 `settings`가 없음)이면 null. */
fun decodeSettingsState(state: SettingsViewState?): SettingsStateValue? =
    state?.settings?.toJson()?.withoutNulls()?.let(::decodeSettingsState)

/**
 * core 화면 계약 JSON(`SettingsState`, 생성 모델의 `toJson()`과 같은 모양)을 읽는다.
 * 처음 열기 전(`null`)이거나 읽을 수 없으면 null.
 */
fun decodeSettingsState(json: String): SettingsStateValue? =
    runCatching { JSONObject(json) }.getOrNull()?.let(::decodeSettingsState)

private fun decodeSettingsState(root: JSONObject): SettingsStateValue {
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
        hasError = root.optString("status") == "error",
    )
}
