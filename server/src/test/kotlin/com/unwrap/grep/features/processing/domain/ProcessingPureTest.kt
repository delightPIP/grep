package com.unwrap.grep.features.processing.domain

import java.net.Inet6Address
import java.net.InetAddress
import java.net.URI
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 열지 않는 주소(ARC-006), 태그 값(ARC-002), HTML 글 꺼내기. */
class ProcessingPureTest {

	@Test
	fun `사설루프백링크로컬CGNAT주소일때_검사하면_막고공인주소는통과시키는지`() {
		// given
		val blocked = listOf("127.0.0.1", "10.1.2.3", "172.16.0.1", "192.168.0.1", "169.254.169.254", "100.64.0.1", "0.0.0.0", "::1", "fd00::1", "fe80::1")
		val allowed = listOf("93.184.216.34", "8.8.8.8", "2606:4700::1111")

		// when
		val blockedResults = blocked.map { AddressGuard.isPublic(InetAddress.getByName(it)) }
		val allowedResults = allowed.map { AddressGuard.isPublic(InetAddress.getByName(it)) }

		// then
		assertTrue(blockedResults.none { it }, "blocked: ${blocked.zip(blockedResults)}")
		assertTrue(allowedResults.all { it })
	}

	@Test
	fun `IPv4를담은IPv6주소일때_검사하면_담긴주소로다시판정하는지`() {
		// given: NAT64(64:ff9b::/96)는 뒤 4바이트가 IPv4다
		val blocked = listOf("64:ff9b::7f00:1", "64:ff9b::a9fe:a9fe", "64:ff9b::a01:203", "64:ff9b::6440:1")
		val allowed = listOf("64:ff9b::5db8:d822")
		val mappedLoopback = Inet6Address.getByAddress(null, ByteArray(10) + byteArrayOf(-1, -1, 127, 0, 0, 1), -1)

		// when
		val blockedResults = blocked.map { AddressGuard.isPublic(InetAddress.getByName(it)) }
		val allowedResults = allowed.map { AddressGuard.isPublic(InetAddress.getByName(it)) }

		// then
		assertTrue(blockedResults.none { it }, "blocked: ${blocked.zip(blockedResults)}")
		assertTrue(allowedResults.all { it })
		assertFalse(AddressGuard.isPublic(mappedLoopback))
	}

	@Test
	fun `전환용이거나예약된IPv6대역일때_검사하면_막는지`() {
		// given: 6to4, Teredo, 문서용, 폐기용, NAT64 로컬용
		val blocked = listOf("2002:7f00:1::1", "2001:0:4136:e378:8000:63bf:3fff:fdd2", "2001:db8::1", "100::1", "64:ff9b:1::1")
		val allowed = listOf("2001:4860:4860::8888", "2606:4700::1111")

		// when
		val blockedResults = blocked.map { AddressGuard.isPublic(InetAddress.getByName(it)) }
		val allowedResults = allowed.map { AddressGuard.isPublic(InetAddress.getByName(it)) }

		// then
		assertTrue(blockedResults.none { it }, "blocked: ${blocked.zip(blockedResults)}")
		assertTrue(allowedResults.all { it })
	}

	@Test
	fun `http가아니거나아이디비밀번호가든주소일때_검사하면_막는지`() {
		// given
		val uris = listOf("ftp://example.com/a", "file:///etc/passwd", "https://user:pw@example.com/", "https:///nohost")

		// when
		val results = uris.map { AddressGuard.isAllowedUri(URI(it)) }

		// then
		assertTrue(results.none { it })
		assertTrue(AddressGuard.isAllowedUri(URI("https://example.com/a?b=1")))
	}

	@Test
	fun `모델이태그를규칙밖으로줄때_정리하면_샵과띄어쓰기를빼고20자넘는것을버리고5개만두는지`() {
		// given
		val raw = listOf("#결제", "Payment Widget", "결제", "가".repeat(21), "UI", "토스", "온보딩", "여섯째")

		// when
		val tags = Tags.normalize(raw)

		// then
		assertEquals(listOf("결제", "paymentwidget", "ui", "토스", "온보딩"), tags)
	}

	@Test
	fun `스크립트와엔티티가든HTML일때_꺼내면_og제목과읽을글만남기는지`() {
		// given
		val html = """
			<html><head><title>대체 제목</title><meta property="og:title" content="겨울 음료 &amp; 트렌드">
			<style>.a{color:red}</style><script>alert('x')</script></head>
			<body><h1>머리말</h1><p>첫 문단 &lt;강조&gt;</p><!-- 숨김 --><p>둘째&nbsp;문단 &#44228;</p></body></html>
		""".trimIndent()

		// when
		val page = HtmlText.parse(html)

		// then
		assertEquals("겨울 음료 & 트렌드", page.title)
		assertEquals("머리말\n첫 문단 <강조>\n둘째 문단 계", page.text)
		assertFalse("alert" in page.text)
	}

	@Test
	fun `헤더에문자인코딩이없고문서가EUCKR이라밝혔을때_꺼내면_문서가밝힌인코딩으로읽는지`() {
		// given
		val html = """<html><head><meta charset="euc-kr"><title>결제 안내</title></head><body><p>카드 결제 본문</p></body></html>"""
		val bytes = html.toByteArray(charset("EUC-KR"))

		// when
		val page = HtmlText.parse(bytes, headerCharset = null)

		// then
		assertEquals("결제 안내", page.title)
		assertEquals("카드 결제 본문", page.text)
	}

	@Test
	fun `헤더가문자인코딩을밝혔을때_꺼내면_헤더의인코딩으로읽는지`() {
		// given
		val html = """<html><head><title>결제 안내</title></head><body><p>카드 결제 본문</p></body></html>"""
		val bytes = html.toByteArray(charset("EUC-KR"))

		// when
		val page = HtmlText.parse(bytes, headerCharset = "euc-kr")

		// then
		assertEquals("결제 안내", page.title)
		assertEquals("카드 결제 본문", page.text)
	}

	@Test
	fun `헤더의문자인코딩이모르는이름이고문서도밝히지않았을때_꺼내면_UTF8로읽는지`() {
		// given
		val html = """<html><head><title>결제 안내</title></head><body><p>카드 결제 본문</p></body></html>"""

		// when
		val page = HtmlText.parse(html.toByteArray(Charsets.UTF_8), headerCharset = "x-none")

		// then
		assertEquals("결제 안내", page.title)
		assertEquals("카드 결제 본문", page.text)
	}

	@Test
	fun `메뉴와바닥글이있고본문영역이있을때_꺼내면_본문영역글만남기는지`() {
		// given
		val html = """
			<html><head><title>  기사
			제목 </title></head><body>
			<header><a href="/">홈</a></header><nav><ul><li>메뉴 하나</li><li>메뉴 둘</li></ul></nav>
			<div class="ad">광고 문구</div>
			<article><h2>소제목</h2><p>본문 첫 줄<br>본문 둘째 줄</p></article>
			<footer>회사 주소</footer></body></html>
		""".trimIndent()

		// when
		val page = HtmlText.parse(html)

		// then
		assertEquals("기사 제목", page.title)
		assertEquals("소제목\n본문 첫 줄\n본문 둘째 줄", page.text)
	}
}
