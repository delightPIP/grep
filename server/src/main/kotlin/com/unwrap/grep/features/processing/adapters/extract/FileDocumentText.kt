package com.unwrap.grep.features.processing.adapters.extract

import com.unwrap.grep.features.processing.domain.DocumentText
import com.unwrap.grep.features.processing.domain.ExtractResult
import com.unwrap.grep.shared.kernel.BoundedZip
import org.apache.pdfbox.Loader
import org.apache.pdfbox.pdmodel.PDDocument
import org.apache.pdfbox.pdmodel.encryption.InvalidPasswordException
import org.apache.pdfbox.text.PDFTextStripper
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Component
import java.io.IOException
import java.util.zip.ZipException

/**
 * PDF는 PDFBox, docx는 표준 라이브러리(zip 안 word/document.xml)로 글자를 꺼낸다.
 * COM-004 표는 docx에 Tika를 적었지만, 본문 글자만 필요해 의존성을 더하지 않았다. 표·각주 글자는 빠질 수 있다.
 */
@Component
class FileDocumentText : DocumentText {

	override fun pdf(bytes: ByteArray): ExtractResult = pdf(bytes, Loader::loadPDF)

	internal fun pdf(bytes: ByteArray, load: (ByteArray) -> PDDocument): ExtractResult = try {
		load(bytes).use { document ->
			val pages = document.numberOfPages
			val stripper = PDFTextStripper().apply { endPage = MAX_PDF_PAGES }
			val text = stripper.getText(document).trim()
			when {
				text.isEmpty() -> ExtractResult.Unreadable
				pages > MAX_PDF_PAGES -> ExtractResult.Text(text, "앞 ${MAX_PDF_PAGES}쪽만 읽음")
				else -> ExtractResult.Text(text)
			}
		}
	} catch (e: InvalidPasswordException) {
		ExtractResult.Encrypted
	} catch (e: IOException) {
		ExtractResult.Unreadable
	} catch (e: RuntimeException) {
		// 깨진 PDF에서 PDFBox가 IOException이 아닌 예외를 낼 때가 있다. 다시 해도 같으므로 글자를 못 꺼낸 것으로 본다(COM-004 규칙 6).
		log.warn("pdf text extraction failed", e)
		ExtractResult.Unreadable
	}

	override fun docx(bytes: ByteArray): ExtractResult = try {
		val xml = documentXml(bytes) ?: return ExtractResult.Unreadable
		val text = xml
			.replace(PARAGRAPH_END, "\n")
			.replace(TAB, "\t")
			.let { RUN_TEXT.findAll(it).joinToString("") { match -> match.groups[1]?.value ?: match.value } }
			.let(::unescapeXml)
			.lines().joinToString("\n") { it.trim() }
			.trim()
		if (text.isEmpty()) ExtractResult.Unreadable else ExtractResult.Text(text)
	} catch (e: ZipException) {
		ExtractResult.Unreadable
	} catch (e: IOException) {
		ExtractResult.Unreadable
	}

	/** 압축 폭탄을 막으려고 document.xml은 [MAX_DOCX_XML_BYTES]까지만 읽고, 그 앞 항목도 상한 안에서만 푼다([BoundedZip]). */
	private fun documentXml(bytes: ByteArray): String? =
		BoundedZip.read(bytes, "word/document.xml", MAX_DOCX_XML_BYTES)?.let { String(it, Charsets.UTF_8) }

	private fun unescapeXml(value: String): String = value
		.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&apos;", "'").replace("&amp;", "&")

	companion object {
		private val log = LoggerFactory.getLogger(FileDocumentText::class.java)

		/** 앞에서부터 읽을 쪽 수(개발자 값). 넘으면 `(앞 N쪽만 읽음)`(ARC-004). */
		const val MAX_PDF_PAGES = 30
		const val MAX_DOCX_XML_BYTES = 10 * 1024 * 1024
		private val PARAGRAPH_END = Regex("</w:p>")
		private val TAB = Regex("<w:tab/>")

		/** `<w:t>글자</w:t>`의 글자(빈 칸이면 빈 글자), 또는 앞에서 바꿔 둔 줄바꿈·탭. */
		private val RUN_TEXT = Regex("<w:t(?:\\s[^>]*)?>([^<]*)</w:t>|\\n|\\t")
	}
}
