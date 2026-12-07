# 2026-12-07 · 터미널 열기·고치기를 Item Repository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 여섯 번째 PR이다. 터미널의 `열기`와 `고치기`가 `ItemDetailAPI`·`ReviseAPI` 대신 `ItemRepository`를 쓴다. 두 API는 터미널 `TerminalData`에서 core `GrepData`로 옮겼다. 저장·가져오기·샘플은 다음 PR로 나눴다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#385 머지 후 다음 영역 진행.

## AI 산출물

- `ItemRepository`(`ItemDomain`), `ItemRepositoryImpl`(`ItemData`)과 테스트, `FakeItemRepository`(`ItemTesting`)
- `TerminalBrowse`·`TerminalCollections`의 호출 교체, 두 모듈의 `GrepData`·`TerminalData` 의존 제거, 명령 모듈 테스트 두 건

## 사람의 판단

- #385 머지와 다음 영역 진행 지시

## 검증

core·Terminal·LoggedIn·App `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

없음.

## 근거 링크

없음(커밋 전)
