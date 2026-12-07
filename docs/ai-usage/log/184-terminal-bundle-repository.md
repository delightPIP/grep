# 2026-12-07 · 터미널 묶음 명령을 BundleRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 네 번째 PR이다. Bundle 영역 모듈(`BundleDomain`·`BundleData`·`BundleTesting`)을 만들고, 터미널 `묶음` 명령과 묶음 `더 보기`가 `BundleAPI` 대신 `BundleRepository`를 쓴다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#383 머지 후 다음 영역 진행.

## AI 산출물

- `BundleRepository`와 결과·값 타입, `BundleRepositoryImpl`·테스트, `FakeBundleRepository`
- 터미널 Dependency·Context·Interactor·명령 모듈, 테스트 의존성, App 조립, iOS Example 연결

## 사람의 판단

- #383 머지와 다음 영역 진행 지시

## 검증

core·Terminal(271)·LoggedIn(20)·App(10) `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## 근거 링크

없음(커밋 전)
