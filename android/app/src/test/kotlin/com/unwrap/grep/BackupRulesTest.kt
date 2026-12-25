package com.unwrap.grep

import com.unwrap.grep.core.SharedPrefsAuthSessionStorage
import com.unwrap.grep.core.SharedPrefsHistoryStore
import com.unwrap.grep.feature.share.adapter.ShareAccount
import com.unwrap.grep.feature.share.adapter.ShareHeldStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory

/**
 * 로그인 토큰, 터미널 기록, 보존한 공유 저장소와 공유로 받아 둔 파일이 자동 백업과 기기 간 전송에서 빠지는지(#408 U17-A-04).
 * 규칙이 없으면 SharedPreferences는 기본으로 백업된다. 저장소 이름이 바뀌면 규칙도 같이 바뀌어야 한다.
 */
class BackupRulesTest {
    private val keptOnDevice = listOf(
        "${SharedPrefsAuthSessionStorage.PREFS_NAME}.xml",
        "${SharedPrefsHistoryStore.PREFS_NAME}.xml",
        "${ShareHeldStore.PREFS_NAME}.xml",
    )

    @Test
    fun 추출규칙을읽었을때_클라우드백업과기기전송모두_토큰과기록과공유저장소를빼는지() {
        // given
        val rules = parse("src/main/res/xml/data_extraction_rules.xml")

        // when
        val cloud = excludedSharedPrefs(rules.getElementsByTagName("cloud-backup").item(0) as Element)
        val transfer = excludedSharedPrefs(rules.getElementsByTagName("device-transfer").item(0) as Element)

        // then
        assertTrue(cloud.containsAll(keptOnDevice))
        assertTrue(transfer.containsAll(keptOnDevice))
    }

    @Test
    fun 옛백업규칙을읽었을때_토큰과기록과공유저장소를빼는지() {
        // given: Android 11 이하는 fullBackupContent를 읽는다(minSdk 28)
        val rules = parse("src/main/res/xml/backup_rules.xml")

        // when
        val excluded = excludedSharedPrefs(rules)

        // then
        assertTrue(excluded.containsAll(keptOnDevice))
    }

    @Test
    fun 두규칙을읽었을때_공유로받아둔파일폴더를빼는지() {
        // given: 파일 폴더(filesDir)는 규칙이 없으면 백업된다
        val extraction = parse("src/main/res/xml/data_extraction_rules.xml")
        val rules = listOf(
            extraction.getElementsByTagName("cloud-backup").item(0) as Element,
            extraction.getElementsByTagName("device-transfer").item(0) as Element,
            parse("src/main/res/xml/backup_rules.xml"),
        )

        // when
        val excluded = rules.map { excludedPaths(it, domain = "file") }

        // then
        assertEquals(List(3) { listOf(ShareAccount.FILES_DIR) }, excluded)
    }

    @Test
    fun 매니페스트를읽었을때_두규칙파일을가리키는지() {
        // given
        val application = parse("src/main/AndroidManifest.xml").getElementsByTagName("application").item(0) as Element

        // when & then
        assertEquals("@xml/data_extraction_rules", application.getAttribute("android:dataExtractionRules"))
        assertEquals("@xml/backup_rules", application.getAttribute("android:fullBackupContent"))
    }

    private fun parse(path: String): Element =
        DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(File(path)).documentElement

    private fun excludedSharedPrefs(parent: Element): List<String> = excludedPaths(parent, domain = "sharedpref")

    private fun excludedPaths(parent: Element, domain: String): List<String> {
        val nodes = parent.getElementsByTagName("exclude")
        return (0 until nodes.length)
            .map { nodes.item(it) as Element }
            .filter { it.getAttribute("domain") == domain }
            .map { it.getAttribute("path") }
    }
}
