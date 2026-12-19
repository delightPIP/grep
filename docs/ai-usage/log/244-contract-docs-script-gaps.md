# 2026-12-19 · 계약·문서·스크립트·시드 일곱 곳

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U1-B-06, U1-B-07, U18-A-10, U6-A-12, U6-A-14, U6-A-16, U20-B-09
- 커밋: 없음(커밋 전)

> **요약** API 계약이 ARC-003에 없는 규칙 번호를 인용하던 것, 찾아둔 검색어 길이 제한이 공백 정리 전 값에 걸리는 것처럼 읽히던 것, 400을 주는 다섯 경로에 400 응답이 없던 것을 고쳤다. 구조 검사 정규식이 속성 붙은 선언·`public import`를 놓치던 것, 개발 규칙 문서가 실제 CI와 어긋나던 것, 마이그레이션 하위 호환 규칙이 없던 것, 데모 시드 태그 `SNS`가 대문자이던 것도 고쳤다.

## 사용 도구

Claude Code(Opus 5.5). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 계획을 순서대로 진행하라고 했다. 아직 나누지 않은 26건을 나눈 결과, 결정 없이 고칠 수 있는 계약·문서·스크립트 묶음이다.

## AI 산출물

- `api/openapi.yaml`: 묶음 경로의 규칙 번호를 ARC-003 현재 번호(3·4·5·6·7·8·10)로(U1-B-06). `SavedSearchRequest.query`에 정리 뒤 길이 기준 설명(U1-B-07, ARC-012). `GET /groups`·`GET /bundles/{name}`·`DELETE /saved-searches`·`GET /items/{number}`·`GET /imports/{id}`에 400(U18-A-10)
- `Scripts/check-architecture.sh`: 규칙 2가 `@MainActor`·`private` 선언을, 규칙 4가 `public import`·`@preconcurrency import`를 잡는다. 파일 목록을 `git ls-files -z`로 읽는다(U6-A-12)
- `docs/dev-team-config.md`: 필수 검사 명령을 CI와 맞추고, 잠금 파일 위치를 채우고, 데스크톱 설치 파일 빌드를 해당 없는 단계에서 뺐다(U6-A-14)
- `docs/planning/deploy-runbook.md`: 마이그레이션 하위 호환 규칙(나눠서 배포, 적용한 파일은 고치지 않음)(U6-A-16)
- `db/seed/demo/seed.json`: S03 태그 `SNS` → `sns`(U20-B-09, 태그 값은 영문 소문자)

## 사람의 판단

- 사용자가 남은 계획을 순서대로 진행하라고 했다. #333 P3 이하 지적 PR은 묻지 않고 올려 CI 통과 시 머지하기로 앞서 정했다.

## 검증

`check-docs.sh`, `check-architecture.sh` 통과. 바꾼 정규식이 `@MainActor final class`·`private final class` 선언을 잡는 것과 `-z` 읽기가 core 파일 196개를 읽는 것을 확인했다. 계약은 YAML 검사 도구가 이 PC에 없어 diff로 들여쓰기만 확인했다. 계약을 읽는 테스트·생성기는 없다.

## AI의 오류와 정정

- `db/migrations/V4__…sql` 주석의 규칙 번호(ARC-003 규칙 26)는 고치지 않았다. 이미 적용한 마이그레이션 파일을 고치면 Flyway 체크섬이 달라 서버가 시작하지 않는다.
- `dev-team-config.md`의 `{{}}` 빈칸(리뷰 스킬·승인 수·병합 권한 등)은 사람이 정할 값이라 그대로 두었다. README의 Android 릴리스 안내도 그대로다.
- 데모 시드를 이미 넣은 DB에는 `SNS`가 남는다. 시드를 다시 넣을 때 바뀐다.

## 근거 링크

- 정책: [ARC-003](../../policies/archive/ARC-003-bundles-as-folders.md), [ARC-012](../../policies/archive/ARC-012-saved-search.md)
