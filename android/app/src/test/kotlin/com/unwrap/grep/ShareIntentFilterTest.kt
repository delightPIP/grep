package com.unwrap.grep

import org.junit.Assert.assertEquals
import org.junit.Test
import org.w3c.dom.Element
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory

/** 공유 목록에 그렙이 보이는 형식이 COM-004의 8종뿐인지(ADR-0031). */
class ShareIntentFilterTest {
    private val accepted = setOf(
        "text/plain",
        "text/markdown",
        "application/pdf",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "image/png",
        "image/jpeg",
        // 표준 이름은 아니지만 JPEG를 이 이름으로 보내는 앱이 있다.
        "image/jpg",
        "image/webp",
        "image/heic",
    )

    @Test
    fun 매니페스트를읽었을때_한건과여러건공유의형식을보면_둘다COM004의8종인지() {
        // given
        val manifest = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(File("src/main/AndroidManifest.xml"))
        val activity = manifest.elements("activity").single { it.getAttribute("android:name") == ".ShareReceiveActivity" }

        // when
        val typesByAction = activity.elements("intent-filter").associate { filter ->
            filter.elements("action").single().getAttribute("android:name") to
                filter.elements("data").map { it.getAttribute("android:mimeType") }.toSet()
        }

        // then
        assertEquals(
            mapOf("android.intent.action.SEND" to accepted, "android.intent.action.SEND_MULTIPLE" to accepted),
            typesByAction,
        )
    }

    private fun org.w3c.dom.Document.elements(tag: String): List<Element> = documentElement.elements(tag)

    private fun Element.elements(tag: String): List<Element> {
        val nodes = getElementsByTagName(tag)
        return (0 until nodes.length).map { nodes.item(it) as Element }
    }
}
