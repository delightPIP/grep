package com.unwrap.grep.core

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AuthorizeUrlTest {
    private val config = AuthConfig(supabaseUrl = "https://x.supabase.co/", supabaseAnonKey = "k")

    @Test
    fun 구글로그인일때_로그인주소를만들면_iOS와같은돌아올주소와계정고르기를붙이는지() {
        // given & when
        val url = AndroidAuthPort.buildAuthorizeUrl(config, "google", "ch")

        // then
        assertTrue(url.startsWith("https://x.supabase.co/auth/v1/authorize?provider=google"))
        assertTrue(url.contains("redirect_to=grep%3A%2F%2Fauth-callback"))
        assertTrue(url.endsWith("&prompt=select_account"))
    }

    @Test
    fun 깃허브로그인일때_로그인주소를만들면_계정고르기를붙이지않는지() {
        // given & when
        val url = AndroidAuthPort.buildAuthorizeUrl(config, "github", "ch")

        // then
        assertFalse(url.contains("prompt="))
        assertTrue(url.contains("code_challenge=ch&code_challenge_method=S256"))
    }
}
