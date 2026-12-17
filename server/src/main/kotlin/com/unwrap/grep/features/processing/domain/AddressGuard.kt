package com.unwrap.grep.features.processing.domain

import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import java.net.URI

/**
 * ARC-006 열지 않는 주소: 사설망·로컬·클라우드 관리용 주소, 주소 안 아이디·비밀번호, http(s)가 아닌 주소.
 * 리디렉션마다 다시 부른다(규칙 4).
 */
object AddressGuard {
	private val ALLOWED_SCHEMES = setOf("http", "https")
	private const val V4_OFFSET = 12
	private val V4_MAPPED_PREFIX = ByteArray(10) + byteArrayOf(0xFF.toByte(), 0xFF.toByte())
	private val NAT64_PREFIX = byteArrayOf(0x00, 0x64, 0xFF.toByte(), 0x9B.toByte()) + ByteArray(8)

	/** 주소 모양만 본다. 호스트 이름 풀이는 [isPublic]으로 따로 한다. */
	fun isAllowedUri(uri: URI): Boolean =
		uri.scheme?.lowercase() in ALLOWED_SCHEMES && !uri.host.isNullOrEmpty() && uri.rawUserInfo == null

	/**
	 * 공인 주소만 true. 사설·루프백·링크 로컬(169.254 클라우드 메타데이터 포함)·멀티캐스트·CGNAT·IPv6 ULA는 막는다.
	 * IPv4를 담은 IPv6 주소는 담긴 IPv4로 다시 판정하고, 전환용(6to4·Teredo)과 예약 대역은 막는다.
	 */
	fun isPublic(address: InetAddress): Boolean {
		if (address.isAnyLocalAddress || address.isLoopbackAddress || address.isLinkLocalAddress ||
			address.isSiteLocalAddress || address.isMulticastAddress
		) return false
		val bytes = address.address
		return when (address) {
			is Inet4Address -> isPublicV4(bytes.map { it.toInt() and 0xFF })
			is Inet6Address -> isPublicV6(bytes)
			else -> false
		}
	}

	private fun isPublicV6(bytes: ByteArray): Boolean {
		embeddedV4(bytes)?.let { return isPublic(InetAddress.getByAddress(it)) }
		val first = word(bytes, 0)
		val second = word(bytes, 2)
		return when {
			(first and 0xFE00) == 0xFC00 -> false // ULA fc00::/7
			first == 0x2002 -> false // 6to4 2002::/16
			first == 0x2001 && second == 0x0000 -> false // Teredo 2001::/32
			first == 0x2001 && second == 0x0DB8 -> false // 문서용 2001:db8::/32
			first == 0x0064 && second == 0xFF9B -> false // NAT64 가운데 64:ff9b::/96이 아닌 나머지(로컬용 64:ff9b:1::/48 포함)
			first == 0x0100 && second == 0 && word(bytes, 4) == 0 && word(bytes, 6) == 0 -> false // 폐기용 100::/64
			else -> true
		}
	}

	/** IPv4를 그대로 담은 주소면 그 IPv4 4바이트: IPv4 매핑(::ffff:a.b.c.d), IPv4 호환(::a.b.c.d), NAT64(64:ff9b::/96). */
	private fun embeddedV4(bytes: ByteArray): ByteArray? {
		val head = bytes.copyOfRange(0, V4_OFFSET)
		val embeds = head.contentEquals(V4_MAPPED_PREFIX) || head.contentEquals(NAT64_PREFIX) || head.all { it == 0.toByte() }
		return if (embeds) bytes.copyOfRange(V4_OFFSET, bytes.size) else null
	}

	private fun word(bytes: ByteArray, index: Int): Int =
		((bytes[index].toInt() and 0xFF) shl 8) or (bytes[index + 1].toInt() and 0xFF)

	private fun isPublicV4(octets: List<Int>): Boolean {
		val (a, b) = octets
		return when {
			a == 0 -> false
			a == 100 && b in 64..127 -> false // CGNAT 100.64.0.0/10
			a == 192 && b == 0 && octets[2] == 0 -> false // 192.0.0.0/24
			a == 198 && b in 18..19 -> false // 198.18.0.0/15
			a >= 240 -> false // 예약·브로드캐스트
			else -> true
		}
	}
}
