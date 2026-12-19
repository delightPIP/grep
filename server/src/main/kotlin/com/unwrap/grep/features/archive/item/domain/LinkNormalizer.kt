package com.unwrap.grep.features.archive.item.domain

import com.unwrap.grep.shared.kernel.IdnUrls
import java.net.URI
import java.net.URISyntaxException

/** [value]는 같은 링크 판정에만 쓰는 정규화 주소, [host]는 출처로 보여 줄 호스트다. */
data class NormalizedLink(val value: String, val host: String)

/**
 * COM-001 값 표대로 링크 주소를 정규화한다. http·https가 아니거나 호스트가 없으면 null(클라이언트가 글로 보낸다).
 * 주소가 [MAX_LINK_BYTES]를 넘어도 null이다(COM-005 값). 같은 링크 판정 색인이 긴 값을 받지 못한다.
 * 값 표에 없는 부분(포트, 경로 대소문자, 퍼센트 인코딩)은 건드리지 않는다. 사용자 정보(`user@`)는 버린다.
 * 한글 도메인은 정규화 주소에서 퍼니코드(`xn--`)로 맞춰, 한글로 붙이든 퍼니코드로 붙이든 같은 링크로 본다. 출처 호스트는 한글로 보인다.
 */
object LinkNormalizer {
	private val TRACKING_PARAMS = setOf("fbclid", "gclid", "igsh", "si", "ref_src")
	private const val TRACKING_PREFIX = "utm_"
	private const val SHORT_YOUTUBE_HOST = "youtu.be"

	/** UTF-8 바이트. 영문·숫자 주소면 글자 수와 같다. */
	const val MAX_LINK_BYTES = 2048

	fun normalize(raw: String): NormalizedLink? {
		val trimmed = raw.trim()
		if (trimmed.toByteArray().size > MAX_LINK_BYTES) return null
		val prepared = encodeUnsafeUriChars(IdnUrls.toAsciiHost(trimmed))
		val uri = try {
			URI(prepared)
		} catch (_: URISyntaxException) {
			return null
		}
		if (uri.scheme?.lowercase() !in setOf("http", "https")) return null
		val (rawHost, parsedPort) = extractHostAndPort(uri) ?: return null

		var host = rawHost.removePrefix("www.")
		var path = uri.rawPath.orEmpty()
		val params = uri.rawQuery.orEmpty().split('&').filter { it.isNotEmpty() }.toMutableList()

		if (host == SHORT_YOUTUBE_HOST) {
			val videoId = path.trim('/')
			if (videoId.isNotEmpty() && '/' !in videoId) {
				host = "youtube.com"
				path = "/watch"
				params += "v=$videoId"
			}
		}

		path = path.removeSuffix("/")
		val query = params
			.filterNot { isTracking(it.substringBefore('=')) }
			.sortedBy { it.substringBefore('=') }
			.joinToString("&")
		val port = if (parsedPort == -1) "" else ":$parsedPort"
		val fragment = uri.rawFragment?.takeIf { it.startsWith("/") }

		val value = buildString {
			append("https://").append(host).append(port).append(path)
			if (query.isNotEmpty()) append('?').append(query)
			if (fragment != null) append('#').append(fragment)
		}
		return NormalizedLink(value, IdnUrls.toUnicodeHost(host))
	}

	/**
	 * `java.net.URI`가 거부하지만 브라우저가 복사해 주는 문자(`|`, `{`, `}`, `^`, `` ` ``, `"`, `\`)를
	 * 경로·쿼리·프래그먼트에서만 퍼센트 인코딩한다(U18-A-04).
	 */
	private fun encodeUnsafeUriChars(url: String): String {
		val schemeEnd = url.indexOf("://")
		if (schemeEnd < 0) return url
		val authorityStart = schemeEnd + 3
		val restStart = url.indexOfAny(charArrayOf('/', '?', '#'), authorityStart)
		if (restStart < 0) return url
		val prefix = url.substring(0, restStart)
		val rest = url.substring(restStart)
		val encoded = buildString(rest.length) {
			for (ch in rest) {
				val replacement = UNSAFE_URI_CHARS[ch]
				if (replacement != null) append(replacement) else append(ch)
			}
		}
		return prefix + encoded
	}

	/**
	 * `java.net.URI`는 밑줄(`_`)이 든 호스트에서 `uri.host`를 null로 돌려준다(U18-A-04).
	 * 그 경우 `rawAuthority`에서 사용자 정보를 떼고 호스트·포트를 직접 꺼낸다.
	 */
	private fun extractHostAndPort(uri: URI): Pair<String, Int>? {
		val stdHost = uri.host?.lowercase()?.takeIf { it.isNotEmpty() }
		if (stdHost != null) return stdHost to uri.port
		val authority = uri.rawAuthority?.takeIf { it.isNotEmpty() } ?: return null
		val hostPort = authority.substringAfterLast('@')
		if (hostPort.isEmpty() || hostPort.startsWith("[")) return null
		val colon = hostPort.lastIndexOf(':')
		val hostPart: String
		val port: Int
		if (colon >= 0) {
			hostPart = hostPort.substring(0, colon)
			val portStr = hostPort.substring(colon + 1)
			port = if (portStr.isEmpty()) -1 else portStr.toIntOrNull()?.takeIf { it in 0..65535 } ?: return null
		} else {
			hostPart = hostPort
			port = -1
		}
		if (hostPart.isEmpty() || !UNDERSCORE_HOST.matches(hostPart)) return null
		return hostPart.lowercase() to port
	}

	private val UNSAFE_URI_CHARS = mapOf(
		'|' to "%7C",
		'{' to "%7B",
		'}' to "%7D",
		'^' to "%5E",
		'`' to "%60",
		'"' to "%22",
		'\\' to "%5C",
	)
	private val UNDERSCORE_HOST = Regex("^[a-zA-Z0-9._-]+$")

	/**
	 * 사람이 열 주소(handoff-format 2절 출처). [normalize]와 달리 추적용 꼬리표만 빼고 나머지는 그대로 둔다.
	 * 남은 매개변수가 없으면 `?`도 뺀다.
	 */
	fun withoutTracking(raw: String): String {
		val trimmed = raw.trim()
		val hashAt = trimmed.indexOf('#')
		val beforeFragment = if (hashAt < 0) trimmed else trimmed.substring(0, hashAt)
		val fragment = if (hashAt < 0) "" else trimmed.substring(hashAt)
		val queryAt = beforeFragment.indexOf('?')
		if (queryAt < 0) return trimmed
		val kept = beforeFragment.substring(queryAt + 1).split('&')
			.filter { it.isNotEmpty() && !isTracking(it.substringBefore('=')) }
		val query = if (kept.isEmpty()) "" else "?" + kept.joinToString("&")
		return beforeFragment.substring(0, queryAt) + query + fragment
	}

	private fun isTracking(name: String): Boolean {
		val lower = name.lowercase()
		return lower.startsWith(TRACKING_PREFIX) || lower in TRACKING_PARAMS
	}
}
