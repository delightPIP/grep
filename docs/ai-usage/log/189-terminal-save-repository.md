# 2026-12-07 · 터미널 저장을 SaveRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 여덟 번째 PR이다. 터미널 `담기`·붙여 넣기·끌어다 놓기가 `ItemsAPI.save`·`SaveBatch` 대신 `SaveRepository`를 쓴다. 저장 요청·결과 타입은 `GrepDomain`으로 옮기고 `ItemsAPI`·`SaveBatch`에는 별칭을 남겨 iOS·맥·Android 어댑터는 그대로 둔다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#389 머지 후 다음 영역 진행.

## AI 산출물

- `SaveRequest`·`SaveOutcome`·`SaveUploadResult`·`SaveBatchItem`·`SaveBatchOutcome`과 `SaveTally.add`를 `GrepDomain`으로 옮김
- `SaveRepository`(`ItemDomain`), 구현(`ItemData`)과 테스트, 대역(`ItemTesting`)
- `ItemsAPI.save`에 문자열 멱등성 키 오버로드 추가(UUID 판은 이를 부른다)
- `TerminalSave`의 `GrepData` 의존 제거, 담기 모듈 테스트를 대역 기록으로 바꿈

## 사람의 판단

- 다음 영역 진행 지시

## 검증

core·Terminal·LoggedIn·App `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과. 맥·Android 빌드는 CI로 확인.

## AI의 오류와 정정

1. `ItemsAPI.save` 안에서 매개변수 이름 `save`가 같은 이름의 함수를 가려 컴파일 오류가 났다. `Self.save`로 불렀다.

## 근거 링크

없음(커밋 전)
