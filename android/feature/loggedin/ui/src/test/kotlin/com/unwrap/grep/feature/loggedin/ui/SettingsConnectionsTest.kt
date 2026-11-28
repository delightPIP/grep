package com.unwrap.grep.feature.loggedin.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class SettingsConnectionsTest {
    @Test
    fun 연결과마지막읽음이있을때_설명을만들면_한국날짜두자리로쓰는지() {
        // given
        val connection = SettingsConnectionRow(1, "Claude", "2026-11-19T16:00:00Z", "2026-11-21T00:00:00Z")

        // when
        val sub = connectionSub(connection)

        // then
        assertEquals("연결 11/20  읽음 11/21", sub)
    }

    @Test
    fun 아직읽지않은연결일때_설명을만들면_읽음칸을빼는지() {
        // given & when
        val sub = connectionSub(SettingsConnectionRow(2, "Cursor", "2026-01-04T23:30:00Z", null))

        // then
        assertEquals("연결 01/05", sub)
    }

    @Test
    fun 날짜를읽지못할때_날짜를만들면_받은글그대로쓰는지() {
        // given & when & then
        assertEquals("어제", connectionMonthDay("어제"))
    }
}
