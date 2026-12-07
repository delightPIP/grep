# 2026-12-07 · 터미널 휴지통 명령을 TrashRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 세 번째 PR이다. Item 영역 모듈(`ItemDomain`·`ItemData`·`ItemTesting`)을 만들고, 터미널 `버리기`·`되살리기`·`휴지통`·`휴지통 비우기`와 휴지통 `더 보기`가 `TrashAPI` 대신 `TrashRepository`를 쓴다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#382 머지 후 다음 영역 진행.

## AI 산출물

- `TrashRepository`와 결과 타입, `TrashRepositoryImpl`·테스트, `FakeTrashRepository`
- 터미널 Dependency·Context·Interactor, 명령 모듈, 테스트 의존성, App 조립, iOS Example 연결
- iOS LoggedIn Example에서 앱 어댑터의 같은 이름 타입과 겹치는 두 곳에 모듈 이름을 붙임

## 사람의 판단

- #382 머지와 다음 영역 진행 지시

## 검증

core·Terminal(271)·LoggedIn(20)·App(10) `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. 명령 모듈 테스트를 대역으로 바꾼 뒤 `transport.requests.isEmpty` 단언이 늘 참이 되는 것을 발견해 `trash.trashedNumbers.isEmpty`로 고쳤다.

## 근거 링크

없음(커밋 전)
