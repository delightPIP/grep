package com.unwrap.grep.features.archive.item.domain

import java.net.URI
import java.time.Duration

/** 미리보기를 그리는 형식(ARC-011 값). 목록과 자세히 보기가 같이 쓴다. */
val IMAGE_FORMATS: Set<FileFormat> = setOf(FileFormat.PNG, FileFormat.JPEG, FileFormat.WEBP, FileFormat.HEIC)

/** 원본·미리보기 서명 URL은 5분(COM-006·ARC-011 비고). */
val SIGNED_URL_LIFETIME: Duration = Duration.ofMinutes(5)

/**
 * 목록·찾기·묶음 한 줄의 미리보기 서명 URL(#305). 서명은 서버 안 계산이라 저장소를 따로 부르지 않는다.
 * 이미지가 아닌 자료는 null.
 */
class ItemPreviews(private val storage: ObjectStorage) {
	fun urlOf(item: StoredItem): URI? = item.imagePath?.let { storage.presignGet(it, SIGNED_URL_LIFETIME) }
}
