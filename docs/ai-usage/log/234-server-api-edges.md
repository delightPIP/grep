# 2026-12-19 · 서버 API 경계 다섯 곳 고치기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U1-A-02, U18-A-09, U19-A-05, U19-A-06, U19-B-03
- 커밋: 없음(커밋 전)

> **요약** 쉼표가 든 태그 하나로 찾으면 0건이 나오고, 승인 뒤 돌아갈 주소의 `state`에 `+`가 있으면 값이 어긋나고, 이미 끊긴 연결을 끊은 뒤 같은 연결의 끊김 알림이 또 뜨고, 처리 중에 죽은 작업이 상한 없이 다시 집혔다. 각각 고치고, 연결 끊기의 400 응답을 계약에 적었다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 P4·P5 지적을 영역별 PR로 진행하라고 했다. 서버 둘째 묶음이다.

## AI 산출물

- `BrowseItemsController.kt`: `찾기`의 태그를 값 그대로 받는다. `List<String>`으로 받으면 값이 하나일 때 쉼표로 쪼개졌다(U1-A-02)
- `RedirectLocation.kt`·`ConsentController.kt`: 돌아갈 주소에 붙이는 값을 글자 그대로 인코딩한다(U19-A-05)
- `JdbcConnectionRepository.kt`: 이미 끊긴 연결을 끊으면 그 연결의 끊김 알림을 본 것으로 둔다(U19-B-03, ACC-002 규칙 9·11)
- `ProcessingWorker.kt`: 시도 한도를 넘겨 다시 집힌 작업은 처리하지 않고 `failed`로 닫는다. `IOException`도 받아 미뤄 다시 넣는다(U18-A-09)
- `api/openapi.yaml`: `DELETE /connections/{number}`에 400 응답, `BadRequest` 설명에 경로·쿼리 값 포함(U19-A-06)
- 테스트 2개 추가(`RedirectLocationTest`), DB가 필요한 테스트 4개 추가

## 사람의 판단

- P4·P5 지적을 영역별 PR로 진행하기로 했다.

## 검증

`RedirectLocationTest` 2개 중 1개가 구현 전에 실패하는 것을 확인했다(전 코드를 그대로 옮겨 놓고 돌렸다). 다른 1개는 고친 뒤에도 그대로여야 하는 동작이다.

DB가 필요한 테스트 4개는 이 PC에서 돌지 않는다. 구현 전 실패는 보지 못했고 CI로 통과만 확인한다.

- `ReviseItemApiTest` 1: 쉼표가 든 태그 하나로 찾기
- `ConnectionsApiTest` 1: 다른 기기에서 끊겨 알림이 남은 연결을 끊은 뒤 알림 받기
- `ProcessingWorkerTest` 2: 가져오다 `IOException`, 시도 한도를 넘겨 다시 집힌 작업

기존 테스트의 단언은 바꾸지 않았다.

## AI의 오류와 정정

- 돌아갈 주소의 `iss` 값도 이제 `https%3A%2F%2F…`처럼 인코딩돼 나간다. 받는 쪽이 쿼리 값을 풀어 읽으면 같은 값이다. 풀지 않고 글자 그대로 비교하는 도구가 있으면 달라진다. 실제 AI 도구로 연결해 보지 않았다.
- 쉼표 태그 테스트가 CI에서 한 번 실패했다. 테스트용 넣기(`insertSearchRow`)가 태그를 쉼표로 이어 넣어, 넣는 단계에서 태그가 쪼개진 것이었다. 테스트가 태그를 직접 넣게 고쳤다.
- Spring이 값이 하나인 쿼리를 `List<String>`에 묶을 때 쉼표로 쪼개고 `MultiValueMap`은 그대로 준다는 것은, 커밋하지 않은 임시 테스트로 이 PC에서 확인했다(`1,000원` → `1`·`000원` / `1,000원`).
- 공백뿐인 글 저장(U18-A-11)은 묶음에서 뺐다. 정책에 없는 동작을 400으로 바꾸는 일이라 정해야 한다.
- 시도 한도를 넘긴 작업은 본문 없이 `failed`가 된다. 처리 중에 프로세스가 내려간 경우(메모리 부족 등)에만 생긴다.

## 근거 링크

- 정책: [ACC-002](../../policies/account/ACC-002-devices-and-connections.md) 규칙 9·11, [ARC-005](../../policies/archive/ARC-005-save-vs-processing.md) 규칙 5
