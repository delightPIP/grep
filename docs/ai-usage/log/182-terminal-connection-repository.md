# 2026-12-07 · 터미널 연결 명령을 ConnectionRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 두 번째 PR이다. 터미널 `연결`·`연결 끊기`가 `ConnectionsAPI` 대신 `ConnectionRepository`를 쓴다. 도달 신호(COM-010)는 LoggedIn이 넘겨주지 않고 터미널이 조립의 `ReachabilitySource`로 직접 받는다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#381 머지 후 다음 영역 진행.

## AI 산출물

- `ConnectionRepository`에 `list`·`end`, 값 `ConnectionOutcome`·`ConnectionList`·`EndedConnection`, `ConnectionRepositoryImplTests`
- `ConnectionTesting`(`FakeConnectionRepository`). `GrepCoreTesting` 경로를 `Testing/Sources`로 옮겨 영역 대역 폴더와 겹치지 않게 함
- `TerminalDependency`·`TerminalContext`에 `connectionRepository`·`reachability`, LoggedIn에서 `reachability` 제거
- iOS Terminal·LoggedIn Example에 대역 연결, `ios/Project.swift` Example 의존성

## 사람의 판단

- #381 머지와 다음 영역 진행 지시

## 검증

core·LoggedIn·Terminal·App `swift test` 통과, `tuist generate` 후 `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과(CI가 빌드하지 않는 대상), `check-architecture.sh`·`check-docs.sh` 통과.

## 근거 링크

없음(커밋 전)
