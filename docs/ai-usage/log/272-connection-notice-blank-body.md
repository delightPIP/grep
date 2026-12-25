# 2026-12-25 · 서버: 빈 본문 자료와 연결 끊김 알림

- 작성자: kiseok
- 이슈·PR: #488(전체 리뷰 #333의 U20-A-07·U1-B-01·U2-A-02)
- 커밋: 없음(커밋 전)

> **요약** 본문이 완전히 빈 자료는 요약하지 않고 `글자 없음`으로 둔다. `연결 끊기`를 한 기기를 뺀 다른 기기에 끊김을 알리고, 알림은 앱이 읽었다고 알린 뒤에 본 것으로 표시한다. 알림 방식은 AI가 대안을 비교해 골랐고 ADR-0030을 `제안`으로 두었다.

## 사용 도구

Claude Code(Opus 5.6), superpowers:test-driven-development 스킬.

## 요청

이슈 #488의 세 지적을 실패하는 테스트부터 써서 고치고 로컬 커밋까지 한다. 누가 알림을 봤는지 남기는 방식은 대안을 비교해 고르고 ADR로 남긴다. 맡은 폴더는 `server/`, `api/`, `db/migrations/`, core의 `ConnectionNoticesAPI.swift`다.

## AI 산출물

- 빈 본문(U20-A-07): `ProcessingWorker`가 본문이 비면 요약을 부르지 않고 `blocked`(`no_text`)로 끝낸다. HTML·글 링크와 md·txt 파일에 같이 적용된다. HTML에서 읽은 제목은 `ProcessingOutcome.Blocked.fetchedTitle`로 넘겨, 제목이 주소로 되돌아가지 않게 한다
- 다른 기기에서 끊음(U1-B-01): V11에서 `connections.ended_by_session_id`를 더했다. `연결 끊기`는 끊은 세션을 남기고, 끊은 세션과 끊긴 뒤에 시작한 세션에는 알리지 않는다. 끊은 기기가 같은 요청을 다시 보내도 다른 기기의 알림은 남는다
- 응답을 잃은 알림(U2-A-02): `POST /connections/notices`가 본문 `seen`에 적힌 연결만 본 것으로 표시한다. core는 `seen: []`로 받고 읽은 뒤 번호를 보낸다. 본문 없이 부르는 옛 앱에는 전처럼 돌려주는 순간 본 것으로 표시한다
- [ADR-0030](../../adr/ADR-0030-connection-notice-seen-ack.md), 계약 `api/openapi.yaml`
- 새 테스트: `ProcessingWorkerBlankBodyTest`, `ConnectionNoticesControllerTest`, `ConnectionNoticesApiTest`. 더한 테스트: `ProcessingWorkerTest`, `ConnectionRepositoryImplTests`

## 사람의 판단

- 서버 테스트에 필요한 Docker를 켜지 않기로 했다. Postgres 테스트는 PR의 CI로 확인한다
- ADR-0030은 개발자 확인 전이다

## 검증

- 빈 본문 테스트 2건과 core 알림 테스트 4건은 구현 전에 실패하는 것을 확인했다
- `ConnectionNoticesControllerTest`는 구현 뒤에 썼다. 요청 분기와 번호 검증을 빼면 3건 가운데 2건이 실패하는 것을 확인하고 되돌렸다
- DB가 필요 없는 서버 테스트와 core 패키지 8개의 `swift test` 통과
- 기존 테스트의 기대값은 하나를 바꿨다. V11이 늘어 `SupabaseLikeSchemaMigrationTest`의 마이그레이션 버전 목록에 `11`을 더했다. 처음에 빠뜨린 것을 교차 리뷰가 찾았고, 승인을 받아 고쳤다. `ConnectionServiceGraceTest`는 가짜 저장소만 바뀐 함수 모양에 맞췄다
- `bash Scripts/check-architecture.sh`, `bash Scripts/check-policy-acceptance.sh`, `bash Scripts/check-docs.sh` 통과

## 검증하지 못한 것

1. Postgres가 필요한 서버 테스트를 로컬에서 돌리지 못했다. `ConnectionNoticesApiTest` 7건과 `ProcessingWorkerTest`에 더한 1건은 실패하는 것도 통과하는 것도 보지 못했다. 새 SQL과 V11 마이그레이션은 CI에서 처음 돈다
2. 실제 기기 두 대로 알림을 보지 않았다

## 발견 사항

1. COM-004 규칙 6은 PDF·docx만 적고 있어, 본문이 빈 HTML·글 파일을 `글자 없음`으로 두는 규칙은 정책에 아직 없다. "거의 빈" 본문의 기준(#411)을 정할 때 함께 적는 것이 좋다

## 근거 링크

이슈 #488, 원래 이슈 #403·#411
