# 2026-12-07 · 터미널 넘기기를 HandoffRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 아홉 번째 PR이다. 터미널 `넘기기`와 복사 측정 이벤트가 `HandoffAPI`·`EventsAPI` 대신 `HandoffRepository`를 쓴다. 비게 된 `TerminalData`와, 더 쓰지 않는 터미널 자체 전송(`httpTransport`·`rawTransport`·`observedTransport`)을 지웠다. 터미널 피처는 이제 `GrepData`를 가져오지 않는다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#390 머지 후 다음 영역 진행.

## AI 산출물

- `HandoffDomain`·`HandoffData`·`HandoffTesting`, `HandoffRepository`·`HandoffOutcome`·`HandoffMethod`, 구현과 테스트
- 측정 이벤트는 도달 신호를 바꾸지 않게 `eventTransport`(조립의 원래 전송)로 보냄
- `TerminalDependency.httpTransport`, `TerminalContext.httpTransport`·`rawTransport`, `TerminalInteractor`의 자체 `ObservedTransport` 삭제
- `docs/architecture.md` 3절 규칙 2의 터미널 예외 삭제, 이전 계획 진행 갱신

## 사람의 판단

- 다음 영역 진행 지시

## 검증

core·Terminal·LoggedIn·App `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. 모듈 연결 보조 스크립트가 `ios/Project.swift`의 LoggedIn Example 의존 줄을 찾지 못해 멈췄다. 그 파일만 손으로 고쳤다.
2. 테스트 조립에서 이벤트 전송을 처음에 없는 이름(`transport`)으로 넘겼다. 각 파일의 원래 전송(`httpTransport`)으로 고쳤다.

## 근거 링크

없음(커밋 전)
