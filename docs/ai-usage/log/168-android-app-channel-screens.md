# 2026-12-04 · Android 화면을 앱 채널로 옮기기(#364 4-1)

- 작성자: Kiseok과 AI
- 이슈·PR: #364, #367(3단계) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** Android 화면 네 개(로그아웃, 터미널, 보관함, 설정)를 웹과 같은 carti-RIBs-Swift 앱 채널로 옮겼다. Swift는 bridge-gen `<피처>ChannelFeature`로 화면을 만들고 Kotlin은 생성된 `ChannelStore`·`<피처>ChannelScreen`으로 그린다. 손 핸들·인코더를 지웠다. 생성된 Kotlin이 컴파일되지 않는 라이브러리 버그 두 개를 찾아 carti-RIBs-Swift를 고쳤고(#75), 0.3.1로 올렸다. 결정은 ADR-0025에 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows, WSL Ubuntu 24.04), Android Swift SDK, Gradle(WSL), carti-RIBs-Swift bridge-gen.

## 요청

- 4단계를 화면(4-1)과 포트(4-2)로 나눠 화면 먼저 하기로 했다. 공유 작업은 4-2에서 화면 없는 채널 세션으로 옮기기로 했다.
- 생성된 Kotlin이 컴파일되지 않자 라이브러리 문제인지 확인을 요청했고, 근거를 본 뒤 "라이브러리 고쳐"로 라이브러리를 고치게 했다.
- 라이브러리 PR은 푸시·PR까지만 맡기고 머지와 0.3.1 태그는 직접 했다.

## AI 산출물

- `Scripts/bridge-gen.sh`: 웹과 Android 생성물을 한 계약 목록으로 두 번 만든다
- 생성물: `android/swift/Sources/GrepBridge/Generated/BridgeCodec.swift`, `android/bridge/.../generated/BridgeModels.kt`
- Android Swift
  - 피처 화면 4개를 `ChannelViewControllable`로 바꿈. 보관함·설정은 터미널 자리에 놓음
  - `AppChannelScreens`, `AndroidChannelScreens`, JNI `nativeChannelReceive`·`onChannelMessage`, `KotlinChannelHost`
  - 지움: `BridgedScreen`, `AndroidScreenSlot`, 화면 핸들 5개, `TerminalStateEncoder`, 보관함·설정 인코더
- Kotlin
  - `AppChannel`, `ChannelScreenView`, `withoutNulls`. `RibHost`는 `FeatureScreen(screen: ChannelScreen)`으로
  - 어댑터: 생성 모델을 받는 디코더 오버로드, 화면이 생성된 액션을 보냄
  - `MainActivity`·데모 앱이 채널 루트를 그림
- carti-RIBs-Swift(PR #75): 포트가 둘 이상일 때 `callShell`의 `else` 위치, case 이름이 계약 타입을 가릴 때 패키지 이름으로 가리키기. 테스트 2개
- 의존 버전: 모든 패키지 carti-RIBs-Swift `from: "0.3.1"`, `Package.resolved` 갱신
- 문서: ADR-0025, `docs/architecture.md` 3절 4항, `android/README.md` 구조 표

## 사람의 판단

- 화면과 포트를 나눠 옮긴다. 공유 작업은 화면 없는 채널 세션으로 한다
- 생성된 Kotlin을 손으로 고치지 않고 라이브러리를 고친다
- 아래 테스트 단언 변경을 보고받고 승인했다
  - `ControllerTests`: `encodedTree`의 `"kind"` 확인 대신 채널에 `LoggedOut`·`Terminal`이 mount됐는지 확인
  - `TabScreensTests`: 보관함·설정이 `archive`·`settings` 자리에 mount되고 `open` 액션 뒤 `"status":"loading"`이 render되는지로 다시 씀. 설정의 첫 render `"null"` 테스트와 `ArchiveFilter(bridgeKind:)` 테스트는 해당 동작·함수가 없어져 지움
  - `TerminalEncoderFeatureTests`: 헬퍼가 생성 코덱을 씀. 새 테스트로 줄 40가지의 생성 코덱 JSON과 화면 계약 JSON이 같은지 확인

## 검증

- Android Swift(WSL): `swift test` 19개 통과
- Gradle(WSL): `test assembleDebug` 성공, Kotlin 테스트 158개 통과(바꾼 Kotlin 테스트 없음)
- `bash Scripts/bridge-gen.sh`: 0.3.1로 다시 만듦. 웹 생성물은 바뀌지 않음
- carti-RIBs-Swift(WSL): `swift build && swift test` 전부 통과, TodoModular Android 생성물 `--check` 변화 없음
- `bash Scripts/check-architecture.sh`, `bash Scripts/check-docs.sh` 통과
- 기기·에뮬레이터에서 앱을 띄워 보지는 않았다

## 검증하지 못한 것

1. 에뮬레이터 실행: 로그인, 터미널 입력, 탭 전환을 실제 화면으로 보지 않았다
2. core·웹 테스트: 0.3.0→0.3.1 사이에 런타임 코드가 바뀌지 않아 다시 돌리지 않았다

## AI의 오류와 정정

1. `GrepBridge`를 가져오는 테스트가 `CSwiftJavaJNI` 모듈을 찾지 못했다. 테스트 타깃에 `SwiftJava`를 더했다(4-2에서 swift-java를 빼면 지운다)
2. JSON 동등성 비교를 `NSDictionary`로 해 Bool·숫자 표현 차이로 실패했다. 경로별 차이를 찾는 비교로 바꿨다
3. 라이브러리 로컬 main이 오래된 것이어서 브랜치를 다시 땄다

## 발견 사항

1. bridge-gen Kotlin 생성기는 포트가 하나뿐인 샘플만 거쳐, 포트가 둘 이상이면 문법 오류가 나는 것을 놓쳤다
2. Kotlin에서 sealed interface 안의 case 클래스는 같은 이름의 바깥 타입을 가린다. Swift에서는 문제가 없는 이름(`ItemDetail` case와 타입)이 Kotlin에서만 깨진다
3. Android의 org.json은 null 값을 `optString`에서 문자열 `"null"`로 돌려준다. 생성 모델의 JSON에서 null 키를 빼야 기존 디코더가 같게 읽는다

## 근거 링크

이슈 #364, PR #367, ADR-0023, ADR-0024, ADR-0025, carti-RIBs-Swift PR #75·#76, 0.3.1
