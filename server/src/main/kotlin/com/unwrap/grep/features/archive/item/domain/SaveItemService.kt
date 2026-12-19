package com.unwrap.grep.features.archive.item.domain

import com.unwrap.grep.features.archive.api.ItemSaveListener
import com.unwrap.grep.shared.kernel.ApiErrorCode
import com.unwrap.grep.shared.kernel.ApiProblem
import com.unwrap.grep.shared.kernel.ContentLimits
import org.slf4j.LoggerFactory
import org.springframework.transaction.support.TransactionTemplate
import java.security.MessageDigest
import java.time.Clock
import java.util.HexFormat
import java.util.UUID

/**
 * 링크·글·파일 저장(ARC-001, ARC-005, COM-001, COM-004).
 * 같은 사용자의 저장은 사용자 행 잠금으로 차례를 세운 뒤, 그 안에서 멱등성 키 → 같은 자료 → 번호 발급 순으로 본다.
 * 그래서 동시에 같은 링크를 보내도 하나만 저장된다.
 */
class SaveItemService(
	private val items: ItemRepository,
	private val uploads: UploadRepository,
	private val storage: ObjectStorage,
	private val transaction: TransactionTemplate,
	private val clock: Clock,
	private val saveListener: ItemSaveListener,
) {
	/** 새로 저장했을 때만 `item_saved`를 남긴다(D-08). 같은 자료·다시 온 요청은 남기지 않는다. */
	fun save(userId: UUID, idempotencyKey: UUID, command: SaveItemCommand): SaveOutcome {
		findByIdempotency(userId, idempotencyKey)?.let { return it }
		val outcome = when (command) {
			is SaveItemCommand.Link -> saveLink(userId, idempotencyKey, command)
			is SaveItemCommand.Text -> saveText(userId, idempotencyKey, command)
			is SaveItemCommand.File -> saveFile(userId, idempotencyKey, command)
		}
		if (outcome is SaveOutcome.Saved) saveListener.itemSaved(userId, outcome.item.kind.value)
		return outcome
	}

	private fun saveLink(userId: UUID, key: UUID, command: SaveItemCommand.Link): SaveOutcome {
		val link = LinkNormalizer.normalize(command.url)
			?: throw ApiProblem.invalidRequest("link must be an http(s) URL with a host")
		val item = NewItem(
			userId = userId, kind = ItemKind.LINK, title = command.url, source = link.host, idempotencyKey = key,
			url = command.url, normalizedUrl = link.value,
		)
		return inSaveTransaction(userId, key) {
			items.findByNormalizedUrl(userId, link.value)?.let { SaveOutcome.existing(it) }
				?: SaveOutcome.Saved(items.insert(item))
		}
	}

	private fun saveText(userId: UUID, key: UUID, command: SaveItemCommand.Text): SaveOutcome {
		ContentLimits.requireText(command.text)
		val item = NewItem(
			userId = userId, kind = ItemKind.TEXT, title = ItemTitles.forText(command.text), source = null,
			idempotencyKey = key, textBody = command.text,
		)
		return inSaveTransaction(userId, key) { SaveOutcome.Saved(items.insert(item)) }
	}

	private fun saveFile(userId: UUID, key: UUID, command: SaveItemCommand.File): SaveOutcome {
		val upload = uploads.findUnconsumed(userId, command.uploadId)
			?: throw ApiProblem.invalidRequest("upload not found or already used")
		val bytes = when (val stored = storage.read(upload.objectPath, MAX_FILE_BYTES)) {
			null -> throw ApiProblem.invalidRequest("file was not uploaded")
			is StoredObject.TooLarge -> {
				discard(upload)
				throw ApiProblem(ApiErrorCode.FILE_TOO_LARGE, fileName = upload.fileName, bytes = stored.size)
			}
			is StoredObject.Content -> stored.bytes
		}
		if (bytes.size.toLong() != upload.declaredSize) {
			discard(upload)
			throw ApiProblem.invalidRequest("uploaded size does not match declared size")
		}
		val format = when (val detection = FileFormatDetector.detect(bytes, upload.fileName)) {
			is FileDetection.Rejected -> {
				discard(upload)
				throw ApiProblem(ApiErrorCode.UNSUPPORTED_FORMAT, fileExtension = detection.fileExtension)
			}
			is FileDetection.Accepted -> detection.format
		}
		val contentHash = sha256(bytes)
		val finalPath = "$userId/items/${UUID.randomUUID()}"
		var wroteFinal = false
		val outcome = try {
			inSaveTransaction(userId, key) {
				val existing = items.findByContentHash(userId, contentHash)
				if (existing != null) {
					if (!uploads.claim(upload.id, clock.instant(), upload.objectPath)) {
						throw ApiProblem.invalidRequest("upload already used")
					}
					uploads.linkDuplicate(upload.id, key, existing.number)
					SaveOutcome.existing(existing)
				} else {
					// 저장 성공 뒤 서명 PUT 주소로 덮어쓰지 못하게 확정 키로 옮긴다(U18-A-08).
					storage.put(finalPath, bytes, format.mimeType)
					wroteFinal = true
					if (!uploads.claim(upload.id, clock.instant(), finalPath)) {
						throw ApiProblem.invalidRequest("upload already used")
					}
					val file = StoredFile(finalPath, upload.fileName, format, bytes.size.toLong(), contentHash)
					val item = NewItem(
						userId = userId, kind = ItemKind.FILE, title = upload.fileName, source = format.value,
						idempotencyKey = key, file = file,
					)
					SaveOutcome.Saved(items.insert(item))
				}
			}
		} catch (e: ApiProblem) {
			if (wroteFinal) deleteUnused(finalPath)
			throw e
		} catch (e: RuntimeException) {
			// ARC-005 규칙 1: 레코드를 못 쓰면 원본도 지운다. 트랜잭션이 되돌아가 자리는 다시 안 쓴 상태다.
			if (wroteFinal) deleteUnused(finalPath)
			runCatching { storage.delete(upload.objectPath) }
				.onFailure { log.warn("저장 실패 뒤 원본 삭제 실패: {}", upload.objectPath, it) }
			throw e
		}
		// 임시 업로드 경로의 객체는 확정 키로 옮겼거나 중복이라 더 이상 쓰지 않는다.
		deleteUnused(upload.objectPath)
		return outcome
	}

	private fun findByIdempotency(userId: UUID, key: UUID): SaveOutcome? {
		items.findByIdempotencyKey(userId, key)?.let { return replay(it) }
		val resolvedNumber = uploads.findResolvedItemNumber(userId, key) ?: return null
		return items.findByNumber(userId, resolvedNumber)?.let { SaveOutcome.existing(it) }
	}

	/** 판정은 끝났으므로 못 지워도 결과는 그대로 준다. 자리 행은 이미 지웠으니 경로를 남겨 30일 삭제 작업이 지우게 한다. */
	private fun deleteUnused(objectPath: String) {
		runCatching { storage.delete(objectPath) }.onFailure {
			log.warn("같은 파일의 새 원본 삭제 실패: {}", objectPath, it)
			uploads.recordOrphan(objectPath)
		}
	}

	/** 사용자 행을 잠그고, 그 사이 같은 키로 저장된 자료가 있으면 그것을 돌려준다. */
	private fun inSaveTransaction(userId: UUID, key: UUID, body: () -> SaveOutcome): SaveOutcome =
		transaction.execute {
			items.lockOwner(userId)
			findByIdempotency(userId, key) ?: body()
		}!!

	/** 다시 온 요청이라도 그 자료가 휴지통에 있으면 휴지통에 있다고 답한다(COM-001 규칙 7, ARC-008 규칙 8). */
	private fun replay(item: StoredItem): SaveOutcome =
		if (item.inTrash) SaveOutcome.InTrash(item) else SaveOutcome.Replayed(item)

	private fun discard(upload: UploadSlot) {
		storage.delete(upload.objectPath)
		uploads.delete(upload.id)
	}

	private fun sha256(bytes: ByteArray): String =
		HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes))

	companion object {
		/** COM-005 값: 파일 하나 20MB(공통 열린 질문의 임시값). 20 × 1024 × 1024 바이트로 센다. */
		const val MAX_FILE_BYTES: Long = 20L * 1024 * 1024

		private val log = LoggerFactory.getLogger(SaveItemService::class.java)
	}
}
