package com.unwrap.grep.feature.loggedin.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class SettingsCommandsTest {
    @Test
    fun 설정행의명령일때_보면_웹설정화면과같은터미널명령인지() {
        // given & when & then
        assertEquals("휴지통", SettingsCommands.TRASH)
        assertEquals("로그아웃 모든기기", SettingsCommands.SIGN_OUT_EVERYWHERE)
    }
}
