# 2026-12-17 · iOS·mac 로그인 화면에 모든 기기 로그아웃 알림 두기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U16-A-08(iOS 쪽)
- 커밋: 없음(커밋 전)

> **요약** 모든 기기에서 로그아웃한 뒤 iOS와 mac의 로그인 화면은 `✓ 로그아웃됨`을 보였다. ACC-002 문구는 `✓ 모든 기기 로그아웃됨`이다. 알림 종류를 나누고, iOS 로그인 화면에 없던 테스트 타깃을 만들어 문구와 풀기를 고정했다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

AI가 "iOS 로그인 화면 테스트 타깃을 만든다"를 추천했고 사용자가 그대로 하라고 했다.

## AI 산출물

- `FeatureLoggedOutUI`: `LoggedOutNoticeKind.signedOutEverywhere`와 알림 줄의 굵은 글 `headline`. 화면은 이 값으로 그린다
- `FeatureLoggedOutAdapter`: 코어 알림을 푸는 `LoggedOutNoticeKind.init(_:)`. `signedOutEverywhere`를 `signedOut`으로 합치던 것을 나눴다
- `ios/Project.swift`: 테스트 타깃 `FeatureLoggedOutAdapterTests`(`ios/Features/LoggedOut/Tests/`)
- 테스트 3개(풀기 2, 문구 1). mac 로그인 화면은 같은 어댑터를 써서 함께 바뀐다

## 사람의 판단

- iOS 로그인 화면에 테스트 타깃을 새로 만들기로 했다.

## 검증

`check-architecture.sh`, `check-docs.sh` 통과. iOS는 이 기기에서 빌드할 수 없어 컴파일과 테스트를 CI로만 확인한다. 그래서 테스트가 구현 전에 실패하는 것은 보지 못했다. 기존 테스트 단언은 바꾸지 않았다(이 피처에는 테스트가 없었다). 실제 화면으로는 보지 않았다.

## AI의 오류와 정정

- Android는 이미 `✓ 모든 기기 로그아웃됨`을 따로 그리고 있어 손대지 않았다.
- 알림 문구를 테스트하려고 뷰 안에 흩어져 있던 굵은 글 다섯 가지를 `headline` 하나로 모았다. 글자와 색은 그대로다.

## 근거 링크

- 정책: [ACC-002](../../policies/account/ACC-002-devices-and-connections.md)
