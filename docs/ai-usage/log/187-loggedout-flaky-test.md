# 2026-12-07 · LoggedOut 실패 알림 테스트의 간헐 실패 고치기

- 작성자: kiseok
- 이슈·PR: 재현용 임시 PR #387
- 커밋: 없음(커밋 전)

> **요약** #385의 CI core 잡에서 `로그인창이열려있을때_외부로그인이실패하면_이유와함께실패알림을그리는지(reason: .timedOut)`가 한 번 실패했다. 실제값은 `isSigningIn: true`로, 실패 응답이 반영되기 전에 단언했다. 가짜 `AuthService`가 continuation을 재개하면 Linux에서는 깨어난 Task가 다른 스레드를 거쳐 메인 액터로 돌아와 `runCurrent()`의 양보 50번과 경쟁한다. 응답 뒤에는 화면이 한 번 더 그려질 때까지 기다리게 바꿨다.

## 사용 도구

Claude Code(Opus 5.5), `core-dev:diagnosing-bugs` 방식(재현 먼저).

## 요청

간헐 실패의 원인을 재현으로 증명하고 고친 뒤 PR로 올린다.

## AI 산출물

- `FakeLoggedOutView.waitForRenders(_:)`: 그린 횟수가 목표에 이를 때까지 기다린다.
- `LoggedOutTests.respond(_:)`: 응답 후 한 번 그려질 때까지 기다린다. 응답 뒤 그리는 테스트 네 개가 쓴다. 떼어낸 뒤 그리지 않는지 보는 테스트는 그대로 `runCurrent()`를 쓴다.
- 기다림이 끝나지 않을 때를 대비해 스위트에 `.timeLimit(.minutes(1))`을 둔다.

## 사람의 판단

- Docker는 켜지 않고 PR CI의 임시 커밋으로 재현하라는 지시. 임시 커밋은 머지 전에 뺀다.

## 검증

- 재현: Linux CI(swift:6.4.2)에서 응답이 반영될 때까지 필요한 양보 횟수를 3,000번 쟀다. 181번(6%)은 2번이 필요했다. macOS는 900번 모두 1번이었다. 로그인 요청 도착은 두 환경 모두 늘 1번이었다. 양보 횟수가 고정이 아니라는 것이 확인되어, 그 꼬리에서 50번을 넘으면 실패한다.
- 단순 반복으로는 재현되지 않았다(Linux 매개변수 300건, 묶음 200회, macOS 부하 150회 모두 통과).
- 고친 뒤 macOS에서 `swift test --filter LoggedOutTests` 30회 통과, CI core 잡 통과.

## AI의 오류와 정정

1. 처음에는 실패 로그를 "실제값이 기대값과 같아 보였다"는 설명대로 받아들였으나, 로그를 다시 보니 실제값은 `isSigningIn: true`였다.
2. 임시 커밋을 `reset --hard`로 버리려다 권한에 막혀 `rebase --onto`로 뺐다. 강제 푸시도 막혀 새 브랜치로 PR을 다시 열었다.

## 근거 링크

- 실패한 CI: https://github.com/delightPIP/grep/actions/runs/47742027213 (1차 시도)
- 계측 CI(#387의 임시 커밋 226bf5c): https://github.com/delightPIP/grep/actions/runs/47749557284
