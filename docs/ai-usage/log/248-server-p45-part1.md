# 2026-12-20 · 서버 경계값·제목·이벤트·휴지통·링크 정규화·세마포어

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U1-B-05, U4-B-08, U6-A-10, U8-A-12, U18-A-04, U18-A-11, U18-B-04, U20-A-08, U20-A-13
- 커밋: 없음(커밋 전)

> **요약** 사용자 결정(#463 정책 동기화)에 맞춰 서버 9건의 지적을 반영했다. 파일 서명 URL 유효시간을 5분으로 줄이고, `/events`에 `bundle` 방식·유효 0건 무시·분당 60회 제한을 넣었으며, 공백뿐인 글 400 거절, 휴지통 30일 경계 즉시 차단, 자소 24자·제목 200자 상한, 특수문자·밑줄 호스트 링크 허용, 20MB 파일 처리 세마포어를 추가했다.

## 사용 도구

Antigravity(Gemini).

## 요청

정책 동기화 PR(#463) 머지 뒤, 서버 결정 사항 첫 묶음을 구현해 PR을 올렸다.

## AI 산출물

- `ItemPreviews.kt`: `SIGNED_URL_LIFETIME` 10분 → 5분(U1-B-05, COM-006)
- `MetricEventService.kt` · `EventsController.kt`: `bundle` 방식 허용(U4-B-08), 유효 자료 0건 무시 및 사용자별 분당 60회 호출 제한(U20-A-13)
- `ItemsController.kt`: 공백뿐인 글 `isNotBlank` 검사로 400 거절(U18-A-11)
- `TrashService.kt` · `JdbcTrashRepository.kt`: 휴지통 목록·되살리기에서 30일 경계(`deleted_at >= boundary`) 즉시 적용(U18-B-04, ARC-008)
- `ItemTitles.kt` · `ReviseItemService.kt` · `ProcessingWorker.kt`: 글 자동 제목 `BreakIterator` 자소 24자(U8-A-12), 가져온·고치기 제목 코드 포인트 200자 상한(U20-A-08), 20MB 파일 처리 `Semaphore(2)`(U6-A-10)
- `LinkNormalizer.kt`: `|`·`{`·`}`·`^`·`` ` ``·`"`·`\` 퍼센트 인코딩 및 밑줄 호스트 허용(U18-A-04)
- 테스트: `ItemTitlesTest`, `LinkNormalizerTest`, `MetricEventServiceTest`, `EventsApiTest`, `TrashApiTest`

## 사람의 판단

- #463 이전 사용자 결정대로 구현했다.

## 검증

- 로컬 Gradle 순수 단위 테스트(`ItemTitlesTest`, `LinkNormalizerTest`, `MetricEventServiceTest`, `ProcessingWorkerTest`) 및 `compileTestKotlin` 통과.
- DB 통합 테스트는 CI `server` 잡에서 실행.

## AI의 오류와 정정

- 없음.

## 근거 링크

- 정책: [COM-001](../../policies/common/COM-001-same-link-detection.md), [COM-006](../../policies/common/COM-006-per-user-isolation.md), [ARC-002](../../policies/archive/ARC-002-auto-tags.md), [ARC-008](../../policies/archive/ARC-008-trash-30-days.md), [ARC-011](../../policies/archive/ARC-011-item-detail-view.md)
