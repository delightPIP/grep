package com.unwrap.grep.core

import org.json.JSONArray
import org.json.JSONObject

/**
 * 널 칸을 뺀 사본. 생성 모델의 `toJson()`은 없는 값을 `null`로 싣는데, Android `org.json`의 `optString`은 `null`을
 * 문자열 "null"로 돌려준다. 디코더가 없는 칸으로 읽도록 뺀다.
 */
fun JSONObject.withoutNulls(): JSONObject = JSONObject().also { copy ->
    keys().forEach { key ->
        when (val value = get(key)) {
            JSONObject.NULL -> Unit
            is JSONObject -> copy.put(key, value.withoutNulls())
            is JSONArray -> copy.put(key, value.withoutNulls())
            else -> copy.put(key, value)
        }
    }
}

private fun JSONArray.withoutNulls(): JSONArray = JSONArray().also { copy ->
    for (index in 0 until length()) {
        when (val value = get(index)) {
            is JSONObject -> copy.put(value.withoutNulls())
            is JSONArray -> copy.put(value.withoutNulls())
            else -> copy.put(value)
        }
    }
}
