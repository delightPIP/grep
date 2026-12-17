package com.unwrap.grep.feature.share.adapter

import com.unwrap.grep.feature.share.ui.ShareFailure
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.Base64

class ShareAccountTest {
    private fun token(payload: String): String {
        val body = Base64.getUrlEncoder().withoutPadding().encodeToString(payload.toByteArray())
        return "eyJhbGciOiJIUzI1NiJ9.$body.signature"
    }

    @Test
    fun 접근토큰일때_계정을읽으면_sub를돌려주고읽지못하면null인지() {
        // given & when & then
        assertEquals("user-1", jwtSubject(token("""{"sub":"user-1","role":"authenticated"}""")))
        assertNull(jwtSubject(token("""{"role":"anon"}""")))
        assertNull(jwtSubject("깨진 토큰"))
    }

    @Test
    fun 실패를남길때_저장했다읽으면_이름표와이유와상세가같은지() {
        // given
        val failures = listOf(
            RememberedShareFailure("a.pdf", ShareFailure("tooLarge", fileName = "a.pdf", bytes = 25_165_824L)),
            RememberedShareFailure("https://a.com", ShareFailure("disconnected")),
        )

        // when
        val decoded = decodeFailures(encodeFailures(failures))

        // then
        assertEquals(failures, decoded)
        assertEquals(emptyList<RememberedShareFailure>(), decodeFailures(null))
    }

    @Test
    fun 글이2MB를넘어끝내실패한공유일때_core에넘길JSON을만들면_글크기와상한을싣는지() {
        // given
        val failures = listOf(RememberedShareFailure("긴 글", ShareFailure("textTooLarge", bytes = 2_306_867L)))

        // when
        val reason = org.json.JSONArray(shareFailuresViewJson(failures)).getJSONObject(0).getJSONObject("reason")

        // then
        assertEquals("textTooLarge", reason.getString("kind"))
        assertEquals(2_306_867L, reason.getLong("bytes"))
        assertEquals(2, reason.getInt("limitMegabytes"))
    }

    @Test
    fun 끝내실패한공유일때_core에넘길JSON을만들면_이름과SaveFailure모양인지() {
        // given
        val failures = listOf(
            RememberedShareFailure("a.pdf", ShareFailure("tooLarge", fileName = "a.pdf", bytes = 25_165_824L)),
            RememberedShareFailure("a.zip", ShareFailure("unsupportedFormat", fileExtension = "zip")),
            RememberedShareFailure("https://a.com", ShareFailure("notSignedIn")),
        )

        // when
        val json = org.json.JSONArray(shareFailuresViewJson(failures))

        // then
        val reasons = (0 until json.length()).map { json.getJSONObject(it).getJSONObject("reason") }
        assertEquals(listOf("a.pdf", "a.zip", "https://a.com"), (0 until json.length()).map { json.getJSONObject(it).getString("name") })
        assertEquals(listOf("tooLarge", "unsupportedFormat", "serverError"), reasons.map { it.getString("kind") })
        assertEquals(25_165_824L, reasons[0].getLong("bytes"))
        assertEquals("zip", reasons[1].getString("fileExtension"))
    }
}
