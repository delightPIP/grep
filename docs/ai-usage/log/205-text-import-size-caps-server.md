# 2026-12-17 · 글 본문 2MB, 북마크 파일 8MB 상한(서버)

- 작성자: kiseok
- 이슈·PR: #404 (전체 리뷰 #333의 지적 U1-A-03)
- 커밋: 없음(커밋 전)

> **요약** 글 저장과 북마크 가져오기는 본문 크기 상한이 없었다. 서버가 글은 2MB, 북마크 파일은 8MB까지만 받고, 넘으면 저장·가져오기를 시작하지 않고 413과 크기를 돌려준다. 클라이언트가 이 응답을 정한 문구로 보이는 일은 다음 PR에서 한다. 그 전까지는 `서버 오류`로 보인다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

앞 PR(#420)에서 미뤄 둔 두 경로의 상한. 사용자가 AI 추천(글 2MB, 북마크 8MB, 넘었을 때 문구)을 승인했다.

## AI 산출물

- `server/.../shared/kernel/ContentLimits.kt`(새 파일): UTF-8 크기를 세어 상한을 넘으면 `text_too_large`·`import_too_large`(413, `bytes`)
- `ApiError.kt`: 오류 코드 두 개
- `SaveItemService.saveText`, `BookmarkImportService.start`: 상한 검사
- `RequestBodyLimitFilter.kt`: 두 경로는 내용 상한의 두 배까지 읽고, 넘으면 읽지 않고 같은 코드로 답함
- 테스트: `ContentLimitsTest` 6개(새 파일), `RequestBodyLimitFilterTest` 3개, `SaveItemApiTest`·`ImportsApiTest` 1개씩
- 정책 COM-005 값 표 두 줄·검증 방법·이력, `common/CHANGELOG.md`, `common/open-questions.md`
- `api/openapi.yaml`: 오류 코드, 두 경로의 413, 필드 설명
- `Scripts/check-policy-acceptance.sh`: Server 규칙 두 개

## 사람의 판단

- 글 2MB, 북마크 파일 8MB와 넘었을 때 문구 승인. 북마크를 2MB로 두고 클라이언트가 아이콘을 떼는 대안은 택하지 않음

## 검증

새 단위 테스트는 구현 전에 컴파일되지 않는 것을 확인하고 구현 뒤 통과시켰다. `ContentLimitsTest`, `RequestBodyLimitFilterTest`, `check-docs.sh`, `check-policy-acceptance.sh` 통과. API 테스트 두 개는 Docker가 필요해 로컬에서 돌리지 못했고 CI로 확인한다. 기존 테스트 단언은 바꾸지 않았다. 8MB 북마크 파일을 실제로 가져올 때의 메모리 사용은 재지 않았다.

## AI의 오류와 정정

- 처음에는 서버와 클라이언트 문구를 한 PR로 묶으려 했지만, 문구를 그리는 곳이 웹·iOS·Android·core 두더지로 나뉘어 있어 서버 보호를 먼저 넣기로 했다. 그 사이 넘은 요청은 `서버 오류`로 보인다. 정한 문구는 열린 질문에 적어 두었다.
- 요청 본문을 내용 상한의 두 배까지 읽게 한 것은 AI가 정했다. JSON으로 싸면 따옴표·줄바꿈이 두 글자가 된다. 제어 문자만으로 된 글처럼 더 불어나는 본문은 상한 안이어도 거절된다.
- 동시에 여러 사용자가 8MB 파일을 가져오면 메모리가 모자랄 수 있다. 동시 가져오기 수 제한은 넣지 않았다.

## 근거 링크

없음(커밋 전)
