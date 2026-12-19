package com.unwrap.grep.features.archive.search.adapters.http

import com.unwrap.grep.features.archive.testing.ArchiveApiTestSupport
import org.hamcrest.Matchers.containsString
import org.hamcrest.Matchers.startsWith
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import kotlin.test.Test

/**
 * 목록·찾기·묶음의 `ItemSummary.previewUrl`(#305). 이미지 파일만 5분짜리 서명 URL, 나머지는 null.
 * 근거: openapi ItemSummary, COM-006·ARC-011 비고(서명 URL 5분), COM-006(남의 자료는 목록에 없음).
 */
class ListPreviewUrlApiTest : ArchiveApiTestSupport() {

	private fun saveImageAndLink(token: String) {
		val uploadId = upload(token, "poster.png", PNG)
		saveItem(token, """{"kind":"file","uploadId":"$uploadId"}""").andExpect { status { isCreated() } }
		saveLink(token, "https://example.com/a").andExpect { status { isCreated() } }
	}

	@Test
	fun `이미지와링크가있을때_목록을부르면_이미지에만5분짜리미리보기서명URL을주는지`() {
		// given
		val token = newUser()
		saveImageAndLink(token)

		// when
		val result = listItems(token)

		// then
		result.andExpect {
			status { isOk() }
			jsonPath("$.items[0].number") { value(2) }
			jsonPath("$.items[0].previewUrl") { hasJsonPath(); value(null as Any?) }
			jsonPath("$.items[1].previewUrl") { value(startsWith("https://storage.test/items/")) }
			jsonPath("$.items[1].previewUrl") { value(containsString("expires=300")) }
		}
	}

	@Test
	fun `이미지가찾기에걸렸을때_찾기를부르면_결과에미리보기서명URL을주는지`() {
		// given
		val token = newUser()
		saveImageAndLink(token)
		// 찾기 글은 처리 작업이 채운다. 테스트는 이미지 칸에만 직접 넣는다.
		jdbc.sql("UPDATE items SET search_text = 'poster 반값' WHERE user_id = :userId AND number = 1")
			.param("userId", userIdOf(token)).update()

		// when
		val result = mockMvc.get("/items/search") {
			header("Authorization", "Bearer $token")
			param("q", "poster")
		}

		// then
		result.andExpect {
			status { isOk() }
			jsonPath("$.items[0].number") { value(1) }
			jsonPath("$.items[0].previewUrl") { value(containsString("expires=300")) }
		}
	}

	@Test
	fun `이미지가든묶음을열면_묶음목록에미리보기서명URL을주는지`() {
		// given
		val token = newUser()
		saveImageAndLink(token)
		mockMvc.post("/bundles/{name}/items", "모음") {
			header("Authorization", "Bearer $token")
			contentType = MediaType.APPLICATION_JSON
			content = """{"numbers":[1,2]}"""
		}.andExpect { status { isOk() } }

		// when
		val result = mockMvc.get("/bundles/{name}", "모음") { header("Authorization", "Bearer $token") }

		// then
		result.andExpect {
			status { isOk() }
			jsonPath("$.items[?(@.number == 1)].previewUrl") { value(org.hamcrest.Matchers.hasItem(containsString("expires=300"))) }
			jsonPath("$.items[?(@.number == 2)].previewUrl") { value(org.hamcrest.Matchers.contains(null as Any?)) }
		}
	}

	private companion object {
		val PNG = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A) + ByteArray(32)
	}
}
