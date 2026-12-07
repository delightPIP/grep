# 2026-12-07 · LoggedIn의 /me·연결 알림을 Repository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 첫 PR이다. `LoggedInInteractor`가 직접 부르던 `MeAPI`·`ConnectionNoticesAPI`를 `AccountRepository`·`ConnectionRepository` 뒤로 옮기고, 새 영역 모듈을 목표 위치(`Core/Domain/<영역>`, `Core/Data/<영역>`)에 만들었다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

ADR-0029 PR을 문제없으면 머지하고 다음 단계로 가라는 요청.

## AI 산출물

- `AccountDomain`·`AccountData`·`ConnectionDomain`·`ConnectionData` 타깃, `AccountRepositoryImplTests`
- `ReachabilitySource` 계약. 조립이 만든 `ObservedTransport`를 LoggedIn이 이 계약으로 받아 연결 끊김 신호를 그대로 터미널에 넘긴다
- LoggedIn Dependency·Interactor·테스트 의존성, App 조립 수정

## 사람의 판단

- #380 머지와 2단계 진행 지시

## 검증

LoggedIn·App·Core 패키지 `swift test` 통과, `check-architecture.sh`·`check-docs.sh` 통과. iOS·맥·Android·웹 빌드는 CI로 본다.

## 근거 링크

없음(커밋 전)
