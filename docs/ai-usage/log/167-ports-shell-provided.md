# 2026-12-04 · core 포트를 ShellProvided에 맞추고 웹 포트를 앱 채널 TS 셸로 옮기기(#364)

- 작성자: Kiseok과 AI
- 이슈·PR: #364, #366(2단계) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** core 플랫폼 포트 다섯 개를 carti-RIBs-Swift 0.3.0의 `ShellProvided` 규칙(`async throws(E)`, `ShellCallError` 열거형)에 맞췄다. 웹은 손으로 짠 JavaScriptKit 포트 래퍼를 지우고 bridge-gen이 만든 `ChannelProxy`와 TS `<Port>Shell`로 앱 채널 위에서 포트를 부른다. iOS·맥·Android 구현과 테스트는 바뀐 시그니처에 맞췄다. 결정은 ADR-0024에 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows, WSL Ubuntu 24.04), Wasm·Android Swift SDK, carti-RIBs-Swift bridge-gen, Node(vitest, tsc, vite).

## 요청

- 포트를 채널로 옮기는 단계를 Android 전환보다 먼저 하기로 했다.
- core 포트 시그니처를 `ShellProvided`에 맞게 바꾸는 쪽("바꾸는 걸로 진행해")을 골랐다. iOS·맥 구현이 함께 바뀌는 것을 받아들였다.

## AI 산출물

- core 포트(`core/Core/Ports`)
  - 다섯 포트가 `ShellProvided`를 따르고 메서드는 모두 `async throws(E)`
  - 새 오류: `AuthServiceError`, `ClipboardError`, `HistoryStoreError`. `ClipboardResult`를 지움
  - `SignInResult.failed(reason:)`로 연관값에 이름을 붙임
  - `FilePort.releaseLater` 추가(결과를 기다리지 않는 정리)
- core 호출 지점
  - 토큰·로그아웃은 `try?`, 로그인 실패는 `.failed(reason: .disconnected)`
  - 넘기기 복사 실패는 `ClipboardError`를 받아 기존 `clipboardDenied` 화면으로
  - 터미널 기록 저장·지우기는 앞선 쓰기 뒤에 이어 쓰는 `writeHistory`로 한 줄로 세움
- 웹 Swift: `JSAuthService`·`JSClipboardPort`·`JSFilePort`·`JSHistoryStore`·`JSPromiseValue`·`FetchHTTPTransport`·`PortValues` 지움. `AppChannel.platform(on:)`이 다섯 프록시를 만듦. 생성 코덱 다시 만듦
- 웹 TS
  - 셸: `browser-clipboard`, `browser-file-port`, `local-history-store`를 `<Port>Shell`로 고침
  - 새로 둠: `fetch-transport.ts`(10초 시간 제한), `auth/auth-shell.ts`(예외를 `unreachable`로)
  - `ports/` 아래 손 타입 3개 지움. `app.ts`가 `ChannelShell`을 채널 스토어에 넘김
- iOS·맥: `WebAuthService`, `UnconfiguredAuthService`, `ShareAccountGuard`, `PasteboardClipboardPort`, `URLSessionFilePort`, `UserDefaultsHistoryStore`, 앱·공유 확장·예제의 호출 지점
- Android Swift: `AndroidClipboardPort`(거부 시 `.denied`를 던짐), `ShareSaver`, 라벨 수정
- 문서: ADR-0024, ADR-0023 상태(일부 대체됨), `docs/architecture.md` 2절 3항

## 사람의 판단

- core 포트 시그니처를 carti-RIBs 규칙에 맞춘다. 웹만 따로 감싸는 길은 택하지 않았다
- 아래 테스트 단언 변경을 보고받고 승인했다
  - core: `FakeClipboard.result = .denied` → `failure = .denied`(`TerminalEventsTests`, `TerminalHandoffTests`), 로그인 실패 생성식 `.failed(reason:)`(`LoggedOutTests`)
  - iOS: `PlatformPortsTests` 클립보드 테스트 2개를 던짐 기준으로 다시 씀(이름도 `…_던지지않고글을전달하는지`, `…_denied를던지는지`로 바꿈). 기록 저장소·인증 호출에 `try await`. `ShareAccountGuardTests` 스텁 시그니처
  - 웹: `browser-clipboard.test.ts`, `browser-file-port.test.ts`의 기대값을 `ShellResult` 모양으로, `local-history-store.test.ts`를 async로 다시 씀. 저장 공간 초과는 예외 대신 `unavailable` 실패를 기대
  - 새 테스트: `fetch-transport.test.ts` 3개, `auth-shell.test.ts` 4개

## 검증

- core 패키지 `swift test`(Windows): 모두 통과(Terminal 265개 포함)
- 웹(WSL)
  - `bash Scripts/bridge-gen.sh --check` 통과
  - Wasm `js` 빌드 성공
  - `npm test` 33개 파일 396개 통과
  - `npm run build`(tsc·vite) 성공
- Android Swift(WSL): 빌드 성공, `swift test` 20개 통과
- `bash Scripts/check-architecture.sh`, `bash Scripts/check-docs.sh` 통과
- 웹 화면을 브라우저에서 실제로 띄워 보지는 않았다

## 검증하지 못한 것

1. iOS·맥: Windows라 빌드하지 못했다. 컴파일러 없이 손으로 고쳤으므로 CI에서 확인한다
2. Android Gradle 테스트·APK 빌드: Kotlin 쪽 인터페이스는 바꾸지 않아 돌리지 않았다
3. 웹 HTTP 취소: core 작업이 취소돼도 브라우저 요청은 끝까지 간다. 늦은 응답을 버리는 것은 라이브러리 동작에 기댄다

## AI의 오류와 정정

1. 기록 쓰기 클로저의 오류 타입을 컴파일러가 `any Error`로 추론해 typed throws 변환이 실패했다. 클로저에 `throws(HistoryStoreError)`를 적어 고쳤다
2. `ShareAccountGuard`에서 옵셔널 결과에 `?.flatMap`을 써 문자열의 `flatMap`을 부르게 했다. 옵셔널 `.flatMap`으로 고쳤다
3. Android의 `ClipboardResult` 사용처와 `ShareSaver`의 `try` 누락은 WSL 빌드 오류로 찾아 고쳤다

## 발견 사항

1. 동기·비throwing 구현도 `async throws(E)` 요구를 만족하므로, 시그니처를 안 바꾼 플랫폼 구현은 컴파일러가 잡지 않는다. 호출 지점(`try` 누락)만 잡힌다
2. bridge-gen은 프로토콜 extension의 기본 구현을 무시한다. `signOutEverywhere`처럼 기본 구현이 있는 메서드도 TS 셸이 직접 구현해야 한다

## 근거 링크

이슈 #364, PR #366, ADR-0023, ADR-0024, carti-RIBs-Swift 0.3.0 라이브러리 결정 0043
