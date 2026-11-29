package com.unwrap.grep.features.archive.item.adapters.http

import com.unwrap.grep.features.archive.testing.ArchiveApiTestSupport
import kotlin.test.Test
import org.springframework.test.web.servlet.get

/** GET /items/lookup(이미 저장한 링크 찾기). 근거: COM-003 규칙 5, COM-001, COM-006. 휴지통 자료는 저장한 것으로 보지 않는다(2026-11-29 결정). */
class LinkLookupApiTest : ArchiveApiTestSupport() {

	private fun lookup(token: String?, link: String?) = mockMvc.get("/items/lookup") {
		token?.let { header("Authorization", "Bearer $it") }
		link?.let { param("link", it) }
	}

	@Test
	fun `같은링크를저장해두었을때_찾으면_200과그자료번호를주는지`() {
		// given
		val token = newUser()
		saveLink(token, "https://example.com/a").andExpect { status { isCreated() } }
		saveLink(token, "https://example.com/b").andExpect { status { isCreated() } }

		// when
		val result = lookup(token, "https://example.com/b")

		// then
		result.andExpect {
			status { isOk() }
			jsonPath("$.number") { value(2) }
		}
	}

	@Test
	fun `추적꼬리표와www만다른링크일때_찾으면_같은링크로보는지`() {
		// given: COM-001 정규화
		val token = newUser()
		saveLink(token, "https://example.com/post").andExpect { status { isCreated() } }

		// when
		val result = lookup(token, "http://www.example.com/post/?utm_source=x#top")

		// then
		result.andExpect {
			status { isOk() }
			jsonPath("$.number") { value(1) }
		}
	}

	@Test
	fun `저장하지않은링크이거나다른사용자의링크일때_찾으면_404인지`() {
		// given: COM-006 사용자마다 따로
		val alice = newUser()
		val bob = newUser()
		saveLink(bob, "https://example.com/bob").andExpect { status { isCreated() } }

		// when / then
		lookup(alice, "https://example.com/none").andExpect { status { isNotFound() } }
		lookup(alice, "https://example.com/bob").andExpect { status { isNotFound() } }
	}

	@Test
	fun `같은링크가휴지통에있을때_찾으면_404로알리게하는지`() {
		// given: 휴지통 자료는 사용자 눈에 지운 것이라 다시 묻는다
		val token = newUser()
		saveLink(token, "https://example.com/trash").andExpect { status { isCreated() } }
		moveToTrash(token, 1)

		// when / then
		lookup(token, "https://example.com/trash").andExpect { status { isNotFound() } }
	}

	@Test
	fun `link가없거나http링크가아닐때_찾으면_400invalid_request인지`() {
		// given
		val token = newUser()

		// when / then
		lookup(token, null).andExpect { status { isBadRequest() } }
		lookup(token, "ftp://example.com/a").andExpect {
			status { isBadRequest() }
			jsonPath("$.code") { value("invalid_request") }
		}
	}

	@Test
	fun `토큰이없을때_찾으면_401인지`() {
		// when / then
		lookup(null, "https://example.com/a").andExpect { status { isUnauthorized() } }
	}
}
