# 2026-12-17 · 모든 기기 로그아웃이 실패하면 멈추고 알리기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U2-A-03, U5-A-01
- 커밋: 없음(커밋 전)

> **요약** `로그아웃 모든기기`는 AI 도구 연결 끊기나 갱신 토큰 끊기가 실패해도 `✓ 모든 기기 로그아웃됨`을 띄웠고, iOS와 Android는 이 기기 세션까지 지워 다시 시도할 수 없었다. ACC-002 규칙 4를 고쳐, 하나라도 끊지 못하면 멈추고 `✗ 로그아웃 안 됨: <이유>`와 `→ 다시: 로그아웃 모든기기`를 찍고 이 기기 세션은 남긴다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

AI가 "멈추고 실패를 알리는 쪽"을 추천하고 ACC-002 변경 전·후(규칙 4, 사용자 문구, 검증 방법)를 보였고, 사용자가 그대로 하라고 했다.

## AI 산출물

- 정책 ACC-002: 규칙 4에 실패 처리, 사용자 문구에 "모든 기기 로그아웃 실패" 행, 검증 방법에 실패 경로, 이력과 영역 `CHANGELOG.md`
- core: `ConnectionRepository.revokeAll`이 결과를 돌려준다(`ConnectionsAPI.revokeAll`). `LoggedInInteractor`는 연결 끊기나 전역 로그아웃이 실패하면 로그인 화면으로 가지 않고 `TerminalHandle.showSignOutEverywhereFailed`로 실패 줄을 찍는다
- 웹 `supabase-auth.ts`: `signOut({ scope: "global" })`이 돌려준 `error`를 올린다
- iOS `WebAuthService`, Android `AndroidAuthPort`: 서버가 끊은 뒤에 이 기기 세션을 지운다. 끊지 못하면 세션을 남기고 실패로 답한다
- `Scripts/check-policy-acceptance.sh`: ACC-002 규칙 4 규칙 3개
- 테스트: core 4개, 웹 3개(인증 2, 문구 1), Android 2개, iOS 2개

## 사람의 판단

- 실패해도 로그아웃을 이어 가는 대신, 멈추고 실패로 알리며 이 기기 세션을 남기기로 했다.
- 실패 문구는 COM-010 명령 실패와 같은 꼴로 하기로 했다.

## 검증

core, 웹 인증, Android 테스트가 구현 전에 실패하는 것을 확인했다. core LoggedIn 24개, core Terminal 295개, 웹 426개, Android `./gradlew test`와 `:app:assembleDebug` 통과. `check-policy-acceptance.sh`, `check-docs.sh`, `check-architecture.sh`, `bridge-gen.sh --check` 통과. iOS는 이 기기에서 빌드할 수 없어 CI로만 확인한다. 실제 서버와 실제 화면으로는 보지 않았다.

기존 테스트 단언을 바꾼 곳은 iOS `PlatformPortsTests.swift` 한 곳이다. `서버에닿지못할때_signOutEverywhere를호출하면_이기기세션은지우는지`는 바뀐 규칙 4와 반대라서, 실패를 올리고 세션을 남기는지 보는 테스트로 바꿨다.

## AI의 오류와 정정

- 웹의 실패 문구 테스트는 구현 전에도 통과했다. 화면은 이미 `commandFailed` 줄을 명령 이름과 이유로 그리고 있어서다. 정책 문구를 고정하려고 두었다.
- 로그아웃 요청에 서버가 401·403·404로 답하면 이미 끝난 세션으로 보고 이 기기 세션을 지운다. supabase-js `signOut`이 그렇게 하고, iOS와 Android를 거기에 맞췄다. 정책에는 적지 않았다.
- 인증 계층은 실패 이유를 `unreachable` 하나로만 올린다. 전역 로그아웃 실패는 서버 오류여도 `연결 끊김`으로 보인다. 연결 끊기 실패는 `연결 끊김`·`응답 없음`·`서버 오류`로 나뉜다.
- 연결 끊기가 세션 만료로 답하면 실패 줄 대신 로그인 만료 흐름으로 간다.

## 근거 링크

- 정책: [ACC-002](../../policies/account/ACC-002-devices-and-connections.md)
