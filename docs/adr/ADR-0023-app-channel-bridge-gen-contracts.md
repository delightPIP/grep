### ADR-0023 웹은 carti-RIBs-Swift 앱 채널로 화면을 잇고, core 화면 계약은 bridge-gen 규칙에 맞춘다
- 상태: 일부 대체됨 (포트 → ADR-0024)
- 날짜: 2026-12-04
- 영역: 공통

> **요약** carti-RIBs-Swift 0.3.0에서 `RIBsWeb`이 빠지고 앱 채널(`RIBsChannel`)이 들어왔다. 웹은 화면마다 BridgeJS로 따로 잇던 방식을 버리고 앱 채널 하나로 화면 트리·상태·액션을 주고받는다. 코덱과 TypeScript 타입은 bridge-gen이 core 화면 계약에서 만든다. 이를 위해 core 화면 계약을 bridge-gen 규칙(`<F>Interface.swift`, `<F>ViewState`·`<F>ViewAction`·`<F>Slot`, 이름 붙은 연관값)에 맞춘다.

#### 배경

웹은 화면마다 Swift 쪽 브리지(`LoggedOutBridge`, `LoggedInBridge` 등)와 손으로 만든 JSON(`ViewJSON`)·TypeScript 타입을 두고 `RIBsWeb`의 `WebScreenSlot`으로 그렸다. 0.3.0은 이 제품을 없애고 앱 채널을 표준으로 정했다(라이브러리 결정 0037, 0041, 0044, 0046, 0047). 손으로 맞추던 Swift 상태와 TypeScript 타입은 자주 어긋났다. 0.3.0으로 올린 1단계(#365)는 빠진 타입을 임시 복사본으로 두었으므로 이를 걷어 내야 한다(#364).

#### 결정

1. 웹은 앱 채널 하나로 Swift와 잇는다. Swift 진입점은 `startGrepApp(channelHost:…)`, JS에서 Swift로는 `receiveChannelMessage`다. 화면마다 두던 BridgeJS 브리지와 `ViewJSON` 변환은 웹에서 쓰지 않는다.
2. 화면 코덱(Swift)과 화면 타입·채널 스토어(TypeScript)는 bridge-gen이 만든다(`Scripts/bridge-gen.sh`). 생성물은 커밋하고, CI는 `--check`로 어긋남을 막는다.
3. core 화면 계약을 bridge-gen 규칙에 맞춘다.
   - 피처마다 `core/Features/<F>/Interface/<F>Interface.swift`에 `<F>ViewState` 구조체와 `<F>ViewAction` 열거형을 둔다. 보관함·설정은 `ArchiveViewState`·`SettingsViewState`로 감싼다.
   - 화면 상태가 쓰는 중첩 타입은 extension이 아니라 타입 본문에 둔다.
   - 열거형 연관값에는 이름을 붙인다(예: `saved(item:)`, `submitted(text:)`). JSON 필드 이름이 이 이름을 따른다.
   - 자식 화면 자리는 `<F>Slot` 열거형으로 밝힌다. 터미널은 `TerminalSlot`(archive, settings)을 둔다.
4. 보관함·설정 탭은 웹 조립(`GrepWebApp.swift`)이 터미널 화면의 자리에 놓는다. core LoggedIn 라우터는 바꾸지 않는다.
5. 브라우저 포트(로그인, 클립보드, 파일, 기록 저장소)는 지금처럼 JS 객체로 진입점에 넘긴다. 채널로 옮기는 일(라이브러리 결정 0043 ShellProvided)은 Android 전환 전에 따로 한다. 두더지 판단 입구 `moleHandle`도 BridgeJS로 남긴다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 1단계 임시 복사본(`WebScreenSlot`)을 계속 쓴다 | 라이브러리가 지원을 끊은 코드를 레포가 떠안는다. 다음 버전에서 다시 어긋난다 |
| 앱 채널은 쓰되 코덱·TS 타입은 손으로 유지한다 | Swift 계약과 TS 타입이 어긋나는 문제가 그대로 남는다. 샘플·라이브러리와 다른 길이라 업그레이드마다 손이 간다 |
| core 계약은 그대로 두고 bridge-gen 출력을 웹에서 바꿔 쓴다 | 이름 없는 연관값이 `value`·`arg0`이 되어 뷰 코드가 읽기 어렵다. 변환층을 다시 손으로 유지해야 한다 |

#### 결과

- 얻는 것: Swift 계약을 고치면 TS 타입이 함께 바뀐다. 화면 트리·자리·액션 전달을 라이브러리가 맡아 웹 브리지 코드가 줄어든다. Android도 같은 채널로 옮길 수 있다.
- 비용: 연관값 이름 붙이기로 core·iOS·mac·Android 호출 지점과 테스트 표기가 바뀐다. bridge-gen은 Windows에서 Wasm 빌드와 함께 돌지 않아 WSL이나 CI에서 돌린다. 서버 값 그대로 오는 `BlockedReason`처럼 생성 타입이 예전 손 타입과 다른 곳은 뷰를 맞춰 고쳤다. Android는 3단계까지 `ViewJSON`을 쓴다.

#### 관련

ADR-WEB-007, ADR-0018, ADR-0020, carti-RIBs-Swift 결정 0037·0041·0043·0044·0046·0047, #364, #365
