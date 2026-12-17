# 2026-12-17 · 요청 본문 256KB, 링크 주소 2,048바이트 상한

- 작성자: kiseok
- 이슈·PR: #404 (전체 리뷰 #333의 지적 U20-A-06, U18-A-05, U1-A-03 일부)
- 커밋: 없음(커밋 전)

> **요약** 서버에는 요청 본문 크기 상한이 없었고, 링크 주소 길이 상한도 없어 긴 주소는 색인 한도에 걸려 500이 났다. 요청 본문은 256KB까지만 받고, 링크 주소는 2,048바이트까지만 받게 했다. 둘 다 넘으면 `invalid_request`(400)다. 글 저장과 북마크 가져오기의 본문 상한은 값과 문구가 정해지지 않아 이번에 넣지 않았다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

#333 리뷰 결과의 수정 계획 2단계(보안 묶음). 상한 값은 사용자가 AI 제안을 승인했다.

## AI 산출물

- `server/.../app/RequestBodyLimitFilter.kt`(새 파일): `Content-Length`가 256KB를 넘으면 본문을 읽지 않고 거절. 길이를 밝히지 않은 본문은 256KB까지만 읽히게 감쌈. `POST /items`, `POST /imports`는 제외
- `LinkNormalizer.kt`: 2,048바이트를 넘는 주소는 링크로 보지 않음
- 테스트: `RequestBodyLimitFilterTest` 6개(새 파일), `LinkNormalizerTest` 1개
- 정책 COM-005 값 표 두 줄·검증 방법·이력, `common/CHANGELOG.md`, `common/open-questions.md` 두 줄
- `api/openapi.yaml`: 본문 상한 설명, 링크 `url`의 `maxLength`
- `Scripts/check-policy-acceptance.sh`: Server 규칙 두 개

## 사람의 판단

- 값 승인: `/mcp`·`/events` 256KB, 링크 주소 2,048자에서 400으로 거절, 글 본문·북마크 가져오기 2MB

## 검증

새 테스트는 구현 전에 컴파일되지 않는 것(없는 클래스·상수)을 확인하고 구현 뒤 통과시켰다. `RequestBodyLimitFilterTest`, `LinkNormalizerTest`, `check-docs.sh`, `check-policy-acceptance.sh` 통과. 스프링을 띄우는 서버 전체 테스트는 로컬에 Docker가 없어 CI로 확인한다. 기존 테스트 단언은 바꾸지 않았다. 배포 환경에서 실제 큰 요청을 보내 보지는 않았다.

## AI의 오류와 정정

- 승인받은 범위는 `/mcp`·`/events`였는데 AI가 글 저장·북마크 가져오기를 뺀 모든 경로로 넓혔다. 다른 JSON 경로도 같은 구조라는 검증자 메모를 따른 것이고, 사용자에게 따로 알렸다.
- 승인받은 "2,048자"를 UTF-8 2,048바이트로 구현했다. 막으려는 것이 색인 한도(바이트)라 한글이 든 주소는 글자 수로 세면 넘친다.
- AI가 북마크 가져오기 2MB를 추천했지만, 브라우저가 내보낸 북마크 파일은 아이콘이 들어 있어 2MB를 넘기 쉽다는 점을 뒤늦게 봤다. 추천을 거두고 열린 질문으로 돌렸다. 글 본문 2MB도 넘었을 때 문구가 없어 같이 미뤘다.
- `/events`의 `numbers` 개수 상한은 값이 없어 넣지 않았다. 본문 256KB가 간접 상한이 된다.
- 응답 코드는 413이 아니라 계약에 이미 있는 400 `invalid_request`로 했다. 계약에 새 상태를 더하지 않으려는 선택이다.

## 근거 링크

없음(커밋 전)
