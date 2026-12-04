# 2026-12-04 · 공유 대기열 규칙을 core로 올리기(#336 3부)

- 작성자: Kiseok과 AI
- 이슈·PR: #336, #371(1부) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** 공유 대기열에서 다시 올릴 실패와 끝낼 실패를 나누는 규칙, 다시 시도 상한을 core `GrepDomain`의 `ShareQueueRules`로 모았다. iOS `CoreShareSaver`·`ShareQueueDrainer`와 Android Swift `ShareSaver`가 이 규칙을 쓴다. 상한은 iOS 5회·Android 8회였던 것을 두 앱 모두 5회로 정하고 MOB-003 값에 적었다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows)

## 요청

- #336을 1 → 3 → 2 순서로 진행한다. 1부(#371) 머지 뒤 3부를 한다.

## AI 산출물

- core `GrepDomain`: `ShareQueueRules`(`maxAttempts = 5`, `isRetryable`, `isLastAttempt`)와 테스트
- iOS: `CoreShareSaver`가 `isRetryable`로 거절·다시 시도를 나눔, `ShareQueueDrainer.defaultMaxAttempts`가 core 값
- Android Swift: `ShareSaver.outcome(of: SaveFailure)`가 `isRetryable`을 씀
- Android Kotlin: `MAX_ATTEMPTS` 8 → 5(core와 같은 값이라고 주석), 값 테스트 추가
- 문서: MOB-003 값(다시 시도 상한 5회)·이력, 모바일 CHANGELOG, 모바일 open-questions(세션이 끝났을 때 두 앱 동작 차이)

## 사람의 판단

- 다시 시도 상한은 두 앱 모두 5회로 한다(iOS 5·Android 8 가운데)
- 대기열을 올리다 로그인이 없거나 세션이 끝났을 때의 동작 차이(iOS는 대기열에 둠, Android는 끝내 실패)는 이번에 고치지 않고 열린 질문으로 둔다

## 검증

- core: `swift test --filter ShareQueueRulesTests` 4개 통과. 구현 전에 컴파일 실패(RED)를 먼저 확인했다
- `bash Scripts/check-docs.sh`, `bash Scripts/check-policy-acceptance.sh` 통과
- iOS·Android 빌드와 테스트는 CI에서 확인한다

## 검증하지 못한 것

1. iOS: Windows라 빌드·테스트하지 못했다
2. Android: 이번에는 WSL에서 Gradle·Swift 테스트를 돌리지 않고 CI에 맡겼다
3. Android에서 상한이 8회에서 5회로 줄어 끝내 실패 알림이 더 빨리 뜨는 것을 기기에서 보지 않았다

## AI의 오류와 정정

없음

## 발견 사항

1. 다시 시도할 실패와 끝낼 실패를 나누는 규칙은 iOS·Android 두 Swift 파일에 똑같이 있었다. 상한만 값이 달랐다
2. Android는 다시 시도를 Kotlin(WorkManager 시도 횟수)이 세므로 상한은 Kotlin에 같은 값으로 두었다. Swift가 정하게 하려면 JNI로 시도 횟수를 넘겨야 한다

## 근거 링크

이슈 #336, MOB-003 규칙 3·6, PR #371
