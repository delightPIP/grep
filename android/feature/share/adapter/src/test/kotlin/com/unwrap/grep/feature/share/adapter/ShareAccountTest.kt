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
    fun 끝내실패한공유일때_알림문구를만들면_시트와같은실패문구와이름표인지() {
        // given & when & then
        assertEquals(
            "공유로 저장 안 됨: 20MB 넘음 (a.pdf · 24MB)  a.pdf",
            shareFailureNotice(RememberedShareFailure("a.pdf", ShareFailure("tooLarge", fileName = "a.pdf", bytes = 25_165_824L))),
        )
        assertEquals(
            "공유로 저장 안 됨: 로그인 안 됨  https://a.com",
            shareFailureNotice(RememberedShareFailure("https://a.com", ShareFailure("notSignedIn"))),
        )
    }
}
