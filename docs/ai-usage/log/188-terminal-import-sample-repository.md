# 2026-12-07 · 터미널 가져오기·샘플을 Repository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 일곱 번째 PR이다. 터미널 `가져오기`와 `샘플`이 `ImportAPI`·`SamplesAPI` 대신 `ImportRepository`·`SampleRepository`를 쓴다. 두 API는 `TerminalData`에서 core `GrepData`로 옮겼다. 저장(`ItemsAPI.save`·`SaveBatch`)은 iOS·맥·Android 어댑터도 직접 써서 다음 PR로 나눴다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#386·#388 머지 후 다음 영역 진행.

## AI 산출물

- `ImportRepository`·`ImportStatus`·`SampleRepository`(`ItemDomain`), 구현(`ItemData`)과 테스트, 대역(`ItemTesting`)
- `TerminalSave`의 호출 교체와 `TerminalData` 의존 제거, 샘플 실패 명령 모듈 테스트

## 사람의 판단

- 다음 영역 진행 지시

## 검증

core·Terminal·LoggedIn·App `swift test` 통과, `FeatureTerminalExample`·`FeatureLoggedInExample` 빌드 통과, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. `TerminalSave` 의존 목록을 `sed`로 바꿀 때 같은 줄을 가진 `TerminalHandoff`까지 바뀌어 `TerminalData` 의존이 빠졌다. 링크 오류로 드러났고, 그 줄만 되돌렸다.

## 근거 링크

없음(커밋 전)
