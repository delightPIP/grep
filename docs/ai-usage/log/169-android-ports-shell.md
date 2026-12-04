# 2026-12-04 · Android 포트를 Kotlin 셸로 옮기고 swift-java 빼기(#364 4-2)

- 작성자: Kiseok과 AI
- 이슈·PR: #364, #368(4-1) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** Android 플랫폼 포트 다섯 개와 공유 실패함을 bridge-gen이 만든 Kotlin `<Port>Shell`로 구현하고, Swift는 웹처럼 `<Port>ChannelProxy`로 앱 채널 위에서 부른다. core `ShareFailureInbox`를 `ShellProvided`로 바꿨다. 공유 저장 작업은 화면 없는 채널 세션을 따로 열어 같은 셸을 쓴다. swift-java 핸들·어댑터 12개 파일과 swift-java 의존을 뺐다. 결정은 ADR-0026에 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows, WSL Ubuntu 24.04), Android Swift SDK, Gradle(WSL), carti-RIBs-Swift 0.3.1 bridge-gen, Android 에뮬레이터(x86_64).

## 요청

- 4-1 머지 뒤 "다음 계획"으로 4-2를 진행했다. 공유 작업은 앞서 고른 대로 화면 없는 채널 세션으로 옮긴다.
- 공유 실패함은 ShellProvided로 바꾸는 쪽("ShellProvided로 바꾸기")을 골랐다. core·iOS 호출 지점이 함께 바뀌는 것을 받아들였다.

## AI 산출물

- core
  - `ShareFailureInbox`: `ShellProvided`, `take() async throws(ShareFailureInboxError)`, 새 오류 `ShareFailureInboxError`
  - 터미널: 기록을 되살린 뒤 공유 실패를 `await`로 꺼내고, 꺼내지 못하면 알리지 않음(`loadHistory`로 나눔)
- 생성물: `bash Scripts/bridge-gen.sh`로 다시 만듦(`ShareFailureInboxShell`, `ShareFailureInboxChannelProxy`)
- Kotlin `:bridge`
  - 포트 다섯 개를 셸로 고침, `JsonShareFailureInbox` 새로 둠
  - `SwiftBridge`: 포트를 `AppChannel.useShell`로 넘김, 공유 세션(`saveShared`, `onShareChannelMessage`, `onShareSaveResult`)
  - `AppChannel.useShell`, 테스트용 `org.json` 의존
- `:feature:share:adapter`: `ShareSaveWorker`가 `SwiftBridge.saveShared`를 씀
- Android Swift
  - `ChannelPorts`(여섯 프록시, 공유 저장용 `ShareSaver`), JNI 공유 세션 진입점 3개와 `KotlinShareHost`
  - 지움: 핸들 7개, `swift-java.config`, Swift 포트 어댑터 5개, 포트 전역
- 빌드: `Package.swift`·`bridge/build.gradle.kts`·`build-swift.sh`에서 swift-java 제거
- 문서: ADR-0026, ADR-0025 상태(일부 대체됨), `docs/architecture.md` 3절 3항, `android/README.md`, `settings.gradle.kts` 주석

## 사람의 판단

- 공유 실패함은 손 JNI 콜백이 아니라 ShellProvided로 바꾼다
- 아래 테스트 변경을 보고받고 승인했다
  - core: 새 테스트 `공유실패함을읽지못할때_터미널을열면_공유실패줄을더하지않는지`, `TerminalFixture`에 공유 실패함 주입
  - Android Swift: `AndroidPlatformPortsTests` 3개 삭제(대상 어댑터 삭제)
  - Kotlin: `PlatformPortsTest`를 셸 API로 다시 씀. 기존 6개는 같은 동작을 셸 결과(`ShellResult`)로 확인하고, 공유 실패함 2개를 더함

## 검증

- core(Windows): Terminal 266개, Core 14개, App 10개 통과
- Android Swift(WSL): 호스트 `swift test` 16개 통과, x86_64 교차 빌드 성공
- Gradle(WSL): `test :app:assembleDebug` 성공, Kotlin 테스트 160개 통과, APK에 `libSwiftJava.so` 없음
- 에뮬레이터(x86_64, 로그인 상태)
  - 시작 때 저장된 세션으로 로그인(인증 셸), 이전 터미널 기록 되살림(기록 셸), 자료 44건(HTTP 셸)
  - `pick 48` → `handoff`로 `✓ 복사됨 1건`(클립보드 셸)
  - 다른 앱에서 링크를 공유하면 `ShareSaveWorker`가 `SUCCESS`로 끝나고 `요약 생성 중 1`이 생김(공유 세션)
- `bash Scripts/check-docs.sh`, `bash Scripts/check-architecture.sh` 통과

## 검증하지 못한 것

1. iOS·맥: Windows라 빌드하지 못했다. `ShareFailureLog`는 동기 `take()`로 바뀐 요구를 만족한다고 보고 고치지 않았다. CI에서 확인한다
2. 웹: 생성 코덱·TS가 바뀌었다. 이 PC의 `tsc`는 오래된 BridgeJS 산출물 때문에 관계없는 오류를 내 Wasm 빌드와 웹 테스트는 CI에서 확인한다
3. 에뮬레이터에서 파일 공유(업로드)와 공유 실패 알림 줄은 보지 못했다

## AI의 오류와 정정

1. 공유 요청을 해석하는 함수를 `@MainActor` 타입에 두어 JNI의 비격리 문맥에서 부르지 못했다. `nonisolated`로 고쳤다
2. `:bridge` 단위 테스트가 Android 스텁 org.json으로 돌아 셸 테스트가 실패했다. 다른 어댑터 모듈처럼 `org.json` 테스트 의존을 더했다

## 발견 사항

1. 동기·비throwing 구현은 `async throws(E)` 요구를 만족하므로 iOS·빈 받은 편지함·가짜는 고치지 않아도 된다
2. 공유 저장 작업은 앱이 멈춰도 돌 수 있어, `SwiftBridge.stop`이 공유 세션이 남아 있을 때는 포트를 내리지 않게 했다
3. 에뮬레이터 확인 중 실제 계정에 `https://example.com/channel-share-test` 링크가 저장됐다

## 근거 링크

이슈 #364, PR #368, ADR-0024, ADR-0025, ADR-0026, carti-RIBs-Swift 결정 0043
