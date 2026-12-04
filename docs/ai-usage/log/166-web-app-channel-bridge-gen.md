# 2026-12-04 · 웹을 앱 채널로 옮기고 core 화면 계약을 bridge-gen 규칙에 맞추기(#364 2단계)

- 작성자: Kiseok과 AI
- 이슈·PR: #364, #365(1단계) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** 웹이 화면마다 두던 BridgeJS 브리지와 1단계 임시 `WebScreenSlot`을 지우고 carti-RIBs-Swift 0.3.0 앱 채널(`RIBsChannel`) 하나로 옮겼다. 코덱과 TS 타입은 bridge-gen이 core 화면 계약에서 만든다. 이를 위해 core 화면 계약을 bridge-gen 규칙(`<F>Interface.swift`, `<F>ViewState`·`<F>ViewAction`·`<F>Slot`, 이름 붙은 연관값)에 맞추고, 바뀐 이름을 core·iOS·Android·웹 호출 지점과 테스트에 반영했다. 결정은 ADR-0023에 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows, WSL Ubuntu 24.04), Wasm·Android Swift SDK, carti-RIBs-Swift bridge-gen, Node(vitest, tsc, vite).

## 요청

- 포트를 채널로 옮길지 물었을 때 "화면 먼저, 포트는 따로"를 골랐다.
- 생성 JSON 모양과 core 계약 중 무엇을 맞출지 물었을 때 "최대한 carti-RIBs에 맞춰서 하는 게 맞다"고 했다.
- 라벨 리팩터링으로 테스트 표기가 바뀌는 것을 승인하고 계속 진행하라고 했다.

## AI 산출물

- core 계약
  - `Terminal`·`Archive`·`Settings`의 `Interface` 폴더를 피처 바로 아래로 옮기고 파일을 `<F>Interface.swift`로 바꿈
  - `ArchiveViewState`·`SettingsViewState` 감싸개, `TerminalSlot`(archive, settings) 추가
  - `TerminalViewState.Line`을 구조체 본문으로 옮기고 `limits: TerminalLimits`를 상태에 넣음
  - 이름 없는 연관값에 이름 붙임: `Line` 19개 case, `TerminalViewAction`(text·files), `ArchiveViewAction`(filter·label), `SaveRecovery.retry(command:)`, `LoggedOutViewState.Notice.failed(reason:)`
- 웹 Swift
  - 지움: `LoggedOutBridge`·`LoggedInBridge`·`LoggedInComposer`·`ViewMounts`·`BridgeValues`·`LoggedInStateValue`, `GrepWebSupport`의 `DOM`·`RootScreen`·`WebScreen`·`WebScreenSlot`
  - 새로 둠: 피처별 `ChannelViewControllable` 화면 4개, `HostScreens.swift`, `AppChannel.swift`(`receiveChannelMessage`), `startGrepApp(channelHost:…)`, `Generated/BridgeCodec.swift`
  - 포트 값 해석만 `PortValues.swift`로 남김(`shortcut:` 주석)
- 웹 TS
  - `support/generated/view-state.ts`(생성물), `channel-tree.tsx`, `app-channel.ts`
  - `view-state.ts`는 생성 타입을 다시 내보내도록 고침
  - 로그인·터미널 어댑터를 채널 화면 기준으로 다시 씀. 보관함·설정은 터미널 자리(`TerminalSlot`)의 자식 화면으로 읽음
  - `bridge-state.ts`·`react-screen.tsx` 지움
- `Scripts/bridge-gen.sh`와 CI 웹 단계 `bridge-gen --check`
- iOS
  - 터미널 테스트·예제 앱의 `Line` 생성에 라벨을 붙임
  - `TerminalScreen` 액션, `LoggedInTabsComposer`의 `render(ArchiveViewState/SettingsViewState)`, 보관함 액션 라벨을 고침
- Android Swift: 보관함·설정 화면 `render`, 데모 데이터·핸들·테스트의 라벨을 고침. Kotlin과 `ViewJSON`은 그대로 둠
- 문서: ADR-0023, `docs/architecture.md` 2·3·5절

## 사람의 판단

- 포트(로그인, 클립보드, 파일, 기록 저장소)는 이번에 채널로 옮기지 않고 Android 단계 전에 따로 한다
- 웹에 맞춘 변환층을 두지 않고 core 계약을 carti-RIBs bridge-gen 규칙에 맞춘다
- 라벨 리팩터링에 따른 테스트 표기 변경을 승인했다. 해당 테스트는 아래와 같다
  - core: `TerminalViewJSONTests`, `TerminalHistoryTests`, `TerminalSaveCommandsTests`, `TerminalHandoffCommandsTests` 등의 `Line`·액션 생성식
  - iOS: 터미널 매퍼 테스트, `LoggedInTabsComposerTests`, 보관함 액션 기대값
  - Android: `ControllerTests`, `TerminalEncoderFeatureTests`
  - 웹
    - `adapter.test.tsx`는 채널 하네스로 다시 쓰고 액션 메시지로 단언한다
    - 줄 픽스처에 생성 타입이 요구하는 `null` 필드를 채웠다
    - `BlockedReason` 키를 서버 값(`login_required` 등)으로 바꿨다
- TDD 훅 경고 뒤 아래 두 가지도 따로 보고하고 승인을 받았다
  - `web/support/bridge-state.test.ts` 삭제: 대상인 `bridge-state.ts`를 지웠고, 생성 코덱은 CI `bridge-gen --check`와 라이브러리 왕복 테스트가 맡는다
  - `adapter.test.tsx`: BridgeJS 핸들 mock 호출 대신 앱 채널로 나간 액션 메시지로 같은 동작을 단언한다

## 검증

- core 8개 패키지 `swift test`(Windows): 모두 통과(Terminal 265개 포함)
- 웹(WSL)
  - `bash Scripts/bridge-gen.sh --check` 통과. 생성물을 일부러 바꾸면 종료 코드 1로 실패함을 확인했다
  - Wasm `js` 빌드 성공
  - `npm test` 31개 파일 389개 통과
  - `npm run build`(tsc·vite) 성공
- Android Swift(WSL): `swift test` 20개 통과
- `bash Scripts/check-architecture.sh`, `bash Scripts/check-docs.sh` 통과
- 웹 화면을 브라우저에서 실제로 띄워 보지는 않았다

## 검증하지 못한 것

1. iOS·맥: Windows라 빌드하지 못했다. 라벨 수정은 정규식과 손으로 했고, 이름이 같은 iOS 표현 enum(`TerminalOutputBlockLine.handedOff`·`itemDetail`)을 잘못 고친 곳은 되돌렸다. CI에서 확인한다
2. Android Gradle 테스트·APK 빌드: Kotlin과 JSON 모양은 바꾸지 않아 돌리지 않았다

## AI의 오류와 정정

1. 컴파일러 오류 위치로 라벨을 넣는 임시 스크립트가 오류 열(UTF-8 바이트)과 호출 괄호 위치를 잘못 읽어 `.unknownCommandname:` 같은 잘못된 삽입을 만들었다. 손으로 고치고 스크립트를 고쳤다
2. 처음 쓴 `bridge-gen.sh`는 플러그인이 실패해도 `swift package`가 0으로 끝나 `--check`가 어긋남을 놓쳤다. 출력의 오류 줄로 실패를 판정하게 고쳤다
3. TS 픽스처에 null 필드를 채우는 임시 스크립트가 `period,` 같은 축약 속성을 못 보고 같은 키를 두 번 넣었다. tsc가 잡아 손으로 고쳤다
4. TDD 훅이 테스트 단언 변경을 경고했다. 사용자에게 알리고 승인을 받았다

## 발견 사항

1. bridge-gen은 extension 안에 선언한 중첩 타입을 찾지 못한다. 계약 타입은 본문에 둔다
2. 생성 TS 타입은 Swift 옵셔널을 `T | null` 필수 필드로 만든다. 테스트 픽스처도 null을 적어야 한다
3. `wsl -- bash -lc '...'`로 넘긴 명령의 `$?`는 바깥 셸에서 먼저 풀려 종료 코드를 확인할 수 없다. 스크립트 파일로 돌려야 한다

## 근거 링크

이슈 #364, PR #365, ADR-0023, carti-RIBs-Swift 0.3.0(`c429edb`) 라이브러리 결정 0037·0041·0043·0044·0046·0047
