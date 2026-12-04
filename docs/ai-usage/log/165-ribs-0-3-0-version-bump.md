# 2026-12-04 · carti-RIBs-Swift 0.3.0으로 올리기(#364 1단계)

- 작성자: Kiseok과 AI
- 이슈·PR: #364
- 커밋: 없음(커밋 전)

> **요약** 모든 패키지의 carti-RIBs-Swift를 `exact: "0.1.0"`에서 `.upToNextMinor(from: "0.3.0")`으로 올렸다. 0.3.0이 지운 `RIBsWeb`(`WebScreenSlot`·`WebViewHost`)과 `AndroidScreenSlot`은 웹·Android support 모듈로 임시로 옮겨 동작을 그대로 두었다. 사용자는 #336보다 #364를 먼저 하고, 0.3.0 기준으로 진행하기로 정했다.

## 사용 도구

Claude Code(Claude Opus 5.5), `gh`, Swift 6.4.2(Windows, WSL Ubuntu 24.04), Wasm·Android Swift SDK, Gradle.

## 요청

- 이슈 #336, #364를 파악해 달라고 했다.
- #364는 버전만 올리는 일이 아니라 바뀐 버전에 맞춰 리팩터링하는 일이라고 바로잡았고, #336과 어느 쪽을 먼저 할지 물었다.
- 0.3.0에 맞춰 진행하라고 했다.

## AI 산출물

- 이슈 두 개 요약과 순서 제안: 웹 `MoleBridge`와 Android `:feature:share:adapter`(swift-java `:bridge` 의존)를 #364가 다시 짜므로 #364를 먼저 하고, #336의 맥 링크 확인 버그·core 공유 대기열 규칙·iOS 적용은 따로 해도 된다
- 버전 올리기: core 7개, `web`, `android/swift`의 `Package.swift`, `ios`·`mac`의 `Project.swift`, 각 `Package.resolved`(`ios`·`mac`의 `.package.resolved`는 손으로 pin 갱신)
- `web/Package.swift`에서 `RIBsWeb` 제품 의존 제거, `GrepWebApp.swift`·`DOM.swift`·`RootScreen.swift`의 `import RIBsWeb` 제거
- `web/Sources/GrepWebSupport/WebScreenSlot.swift`: 0.1.0의 `WebScreenSlot`·`WebSlotSubscription`·`WebViewHost`를 그대로 옮김
- `android/swift/Sources/GrepAndroidSupport/AndroidScreenSlot.swift`: 0.1.0의 `AndroidScreenSlot`을 옮김. 라이브러리 내부 함수 `AndroidScreen.renderTree()`를 밖에서 부를 수 없어, 공개 멤버(`state()`·`id`·`kind`)로 같은 `RibState`를 만든다
- 두 파일에 `shortcut:` 주석으로 2·3단계에서 지운다고 적음

## 사람의 판단

- #336보다 #364를 먼저 하기로 했다
- 이슈 본문의 "지금 0.2.0" 설명(실제로는 0.1.0)을 고치지 않고 0.3.0 기준으로 진행하기로 했다

## 검증

- core 8개 패키지 `swift test`(Windows): 모두 통과
- 웹: WSL에서 `swift package --swift-sdk swift-6.4.2-RELEASE_wasm js` 성공, `npm test` 32개 파일 405개 통과, `npm run build` 성공
- Android: WSL에서 `swift test --disable-sandbox` 20개 통과, `./gradlew test assembleDebug -PswiftConfiguration=debug` 성공(`app-debug.apk`)
- 웹·Android 화면을 실제로 띄워 보지는 않았다

## 검증하지 못한 것

1. iOS·맥: Windows라 `tuist generate`·Xcode 빌드를 돌리지 못했다. 0.1.0→0.3.0 사이 `RIBs`·`RIBsSwiftUI` 공개 API는 바뀌지 않았다(라이브러리 `git diff 0.1.0 0.3.0 -- Sources/RIBs Sources/RIBsSwiftUI`가 문서 주석 한 줄뿐). CI에서 확인한다
2. `ios`·`mac`의 `.package.resolved`는 손으로 고쳐 `originHash`가 예전 값이다. Tuist가 다시 계산한다

## AI의 오류와 정정

1. 처음 이슈를 요약할 때 #364를 "버전만 올리는 일"처럼 읽을 수 있게 정리했다. 사용자가 리팩터링까지라고 바로잡았다
2. Windows에서 core 테스트를 웹 빌드와 동시에 돌려 모듈 캐시 충돌(`could not build C module 'SwiftShims'`)이 났다. 따로 다시 돌려 통과를 확인했다

## 발견 사항

1. Windows 호스트에서는 JavaScriptKit의 `PackageToJS` 플러그인과 `BridgeJSTool`이 컴파일되지 않는다(`stderr`, `Foundation.kill` 없음). 웹 Wasm 번들은 WSL이나 CI에서 만든다

## 근거 링크

이슈 #364, carti-RIBs-Swift 0.3.0(`c429edb`), 라이브러리 ADR-0037·0041·0046·0047
