# 2026-12-20 · 서버 임베딩 한도·중복 업로드 멱등성·확정 키 이동·갱신 토큰 1분 유예

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U18-A-06, U18-A-07(나머지), U18-A-08, U19-A-03
- 커밋: 없음(커밋 전)

> **요약** DB 마이그레이션 `V10__server_p45_hardening.sql`과 함께 남은 서버 결정 사항 4건을 반영했다. 임베딩 하루 한도를 성공 건수 기준으로 바꾸고 자료당 실패 3회 상한을 두었으며, 중복·휴지통 파일 저장 재시도 멱등성, 업로드 크기 검증·확정 키 이동·미사용 업로드 청소, AI 도구 연결 갱신 토큰 1분 유예를 구현했다.

## 사용 도구

Antigravity(Gemini).

## 요청

#464 머지 뒤, 남은 서버 결정 사항 4건을 구현해 PR을 올렸다.

## AI 산출물

- `db/migrations/V10__server_p45_hardening.sql`: `items.embedding_succeeded_at`·`embedding_failures`, `uploads.idempotency_key`·`resolved_item_number` 추가
- `Embedding.kt` · `JdbcEmbeddingQueue.kt` · `EmbeddingWorker.kt`: 성공 시각 기준 하루 50건 한도 및 자료당 실패 3회 상한(U18-A-06)
- `Item.kt` · `JdbcItemRepository.kt` · `JdbcUploadRepository.kt` · `UploadService.kt` · `SaveItemService.kt` · `FileFormatDetector.kt`: 중복·휴지통 파일 저장 시 `uploads`에 멱등성 키·기존 자료 번호 연결(U18-A-07), `declared_size` 대조 및 저장 성공 시 확정 키 이동·임시 객체 삭제(U18-A-08)
- `TrashService.kt` · `JdbcTrashRepository.kt`: `purgeExpired()`에서 1시간 지난 미사용 업로드 자리·객체 정리(U18-A-08)
- `ConnectionTokens.kt` · `Connections.kt`: 갱신 토큰 회전 뒤 1분간 직전 토큰 유예 캐시(U19-A-03, ADR-BCK-015 보완)
- 테스트: `ConnectionServiceGraceTest`, `SaveItemApiTest`, `RelatedSearchApiTest`

## 사람의 판단

- #463 이전 사용자 결정대로 구현했다.

## 검증

- 로컬 Gradle `ConnectionServiceGraceTest` 및 `compileTestKotlin` 통과.
- `bash Scripts/check-docs.sh`, `bash Scripts/check-policy-acceptance.sh` 통과.
- DB 통합 테스트는 CI `server` 잡에서 실행.

## AI의 오류와 정정

- 없음.

## 근거 링크

- 정책: [COM-001](../../policies/common/COM-001-same-link-detection.md), [COM-004](../../policies/common/COM-004-accepted-file-formats.md), [ARC-008](../../policies/archive/ARC-008-trash-30-days.md), [ARC-009](../../policies/archive/ARC-009-ai-connection-read-scope.md)
- ADR: [ADR-BCK-015](../../adr/ADR-BCK-015-mcp-connection-oauth.md), [ADR-BCK-016](../../adr/ADR-BCK-016-semantic-search-embedding.md)
