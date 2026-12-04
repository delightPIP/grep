# 2026-12-04 · #364 마무리: Android Package.resolved 정리와 체크리스트 갱신

- 작성자: Kiseok과 AI
- 이슈·PR: #364, #369 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** #369에서 swift-java 의존을 뺐지만 `android/swift/Package.resolved`에 swift-java 계열 고정이 남아 있었다. `swift package resolve`로 다시 만들어 carti-RIBs-Swift와 swift-syntax만 남겼다. #364 체크리스트를 단계별 PR에 맞춰 고쳤다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows), GitHub CLI

## 요청

- #369 CI가 끝나면 머지하고 다음 계획(5단계 문서 정리와 #364 체크리스트 갱신)으로 넘어간다.

## AI 산출물

- `android/swift/Package.resolved`: swift-java, swift-java-jni-core, swift-argument-parser, swift-collections, swift-log, swift-subprocess, swift-system 고정 7개 삭제
- #364 본문 체크리스트 갱신안(단계마다 PR 번호, 하지 않은 항목은 이유)

## 사람의 판단

- #369 머지를 승인했다
- #364 본문 고치기는 내용을 보고 허락했다
- 발표 자료에 남은 옛 구조(swift-java, `ViewJSON`)는 고치지 않기로 했다

## 검증

- 남은 옛 이름(`swift-java`, `AndroidScreenSlot`, `WebScreenSlot`, `RIBsWeb`, 핸들·어댑터 이름)을 로그·ADR 밖에서 `git grep`으로 찾았다. 발표 자료 두 곳만 남았다
- Android 빌드는 CI에서 확인한다

## 검증하지 못한 것

1. Windows 호스트에서 Android를 빌드하지 않았다(WSL에서만 빌드). #364의 해당 항목은 열어 둔다

## AI의 오류와 정정

1. #369에서 `Package.swift`의 의존만 빼고 `Package.resolved`를 다시 만들지 않았다. 이번에 고쳤다

## 발견 사항

1. Windows에서 `swift package resolve`가 무시된 `.build/checkouts/swift-java`의 "uncommitted changes" 때문에 멈췄다. 빌드 캐시라 지우고 다시 돌렸다

## 근거 링크

이슈 #364, PR #365~#369, ADR-0023~ADR-0026
