# 2026-12-07 · 터미널 목록·찾기·찾아두기를 Search Repository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 다섯 번째 PR이다. Search 영역 모듈을 만들고, 터미널의 `최근`·`찾기`·번호로 다시 받기·`찾아두기`가 `BrowseAPI`·`SavedSearchAPI` 대신 `SearchRepository`·`SavedSearchRepository`를 쓴다. 다시 연결 확인(`/health`)은 `ReachabilitySource.checkReachability()`로 옮겼다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#384 머지 후 다음 영역 진행.

## AI 산출물

- `SearchDomain`·`SearchData`·`SearchTesting`, Repository 구현 테스트
- 터미널 명령 모듈 다섯 곳과 Interactor의 호출 교체, 쓰지 않게 된 `GrepData` import 제거
- `BrowseAPI.checkHealth` 삭제, `ObservedTransport.checkReachability()` 추가

## 사람의 판단

- #384 머지와 다음 영역 진행 지시

## 검증

core·Terminal·LoggedIn·App·Archive·Settings `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. 테스트 결과를 거를 때 `suites`(복수)만 보는 정규식을 써서, 명령 모듈 테스트 대상(1 suite) 실패를 처음에 놓쳤다. `failed`로 다시 거르고 `TerminalBrowseCommandsTests`를 대역 결과로 고쳤다. 앞 PR(#383·#384)은 CI가 패키지 테스트를 모두 돌려 통과한 것을 확인했다.
2. 대역으로 바뀐 뒤 늘 참이 되던 `transport.requests.isEmpty` 단언 두 곳을 대역 호출 기록으로 바꿨다.

## 근거 링크

없음(커밋 전)
