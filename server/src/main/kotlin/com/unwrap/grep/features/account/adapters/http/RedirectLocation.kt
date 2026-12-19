package com.unwrap.grep.features.account.adapters.http

import org.springframework.web.util.UriComponentsBuilder

/** 승인 뒤 돌아갈 주소에 결과 값을 붙인다. */
internal object RedirectLocation {
	/**
	 * null인 값은 붙이지 않는다. 값은 변수로 넘겨 글자 그대로 인코딩한다.
	 * 값을 주소에 바로 넣으면 `+`가 그대로 나가 받는 쪽에서 공백이 되고, `{`는 변수 표시로 읽힌다.
	 */
	fun withParams(uri: String, vararg params: Pair<String, String?>): String {
		val builder = UriComponentsBuilder.fromUriString(uri)
		val values = params.mapNotNull { (name, value) -> value?.let { name to it } }.toMap()
		values.keys.forEach { name -> builder.queryParam(name, "{$name}") }
		return builder.encode().buildAndExpand(values).toUriString()
	}
}
