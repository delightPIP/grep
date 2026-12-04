### ADR-0025 Android 화면은 앱 채널로 잇고, Kotlin 디코더는 생성 모델의 JSON을 읽는다
- 상태: 일부 대체됨 (포트 → ADR-0026, 화면 클래스 → ADR-0028)
- 날짜: 2026-12-04
- 영역: Android

> **요약** Android 화면(로그아웃, 터미널, 보관함, 설정)을 웹과 같은 carti-RIBs-Swift 앱 채널로 잇는다. Swift는 bridge-gen이 만든 `<피처>ChannelFeature`로 화면을 만들고, Kotlin은 생성된 `ChannelStore`를 감싼 `AppChannel`과 `<피처>ChannelScreen`으로 그린다. 손으로 짠 화면 핸들·인코더와 core `ViewJSON` 경로는 Android 화면에서 지운다. 플랫폼 포트는 이 단계에서 swift-java로 남긴다.

#### 배경

ADR-0023으로 웹 화면은 앱 채널로 옮겼고, Android는 화면마다 손으로 짠 핸들(`TerminalHandle`, `ArchiveScreenHandle` 등)과 인코더가 core `ViewJSON`을 Kotlin에 넘겼다. 라이브러리 TodoModular Android 샘플은 같은 채널을 JNI 메시지(`nativeChannelReceive`, `onChannelMessage`)와 bridge-gen Kotlin 생성물로 잇는다. #364 4단계에서 Android를 이 길로 옮긴다. 범위가 커서 화면(4-1)과 포트·공유 작업(4-2)으로 나눴다.

#### 결정

1. `Scripts/bridge-gen.sh`가 Android용 Swift 코덱과 Kotlin 모델·스토어(`com.unwrap.grep.generated`)도 만든다. 웹과 같은 계약 목록을 쓴다.
2. Swift 피처 화면(`<피처>AndroidScreen`)은 `ChannelViewControllable<State, Action>`이다. 화면은 `AppChannelScreens`가 채널의 `makeScreen`으로 만들고, 보관함·설정은 웹처럼 가장 최근 터미널의 `TerminalSlot`에 놓는다.
3. JNI는 채널 메시지 두 개만 더한다. Kotlin → Swift `nativeChannelReceive`, Swift → Kotlin `onChannelMessage`. 루트 화면은 샘플처럼 데모 알림만 `onRender`로 보낸다.
4. Kotlin은 샘플의 `AppChannel`·`ChannelScreenView`를 따른다. 앱은 `FeatureScreen(screen: ChannelScreen)`에서 생성된 화면 타입으로 분기한다.
5. Kotlin 상태 디코더는 지금 로직을 두고, 생성 모델을 `toJson()`으로 바꾼 뒤 null 키를 빼고(`withoutNulls`) 읽는다. 생성 코덱 JSON이 예전 화면 계약 JSON과 같은지는 Swift 테스트(터미널 줄 40가지)로 확인한다.
6. 플랫폼 포트(클립보드, 파일, 인증, 기록)와 공유 작업은 swift-java로 남기고 4-2에서 Kotlin 셸과 화면 없는 채널 세션으로 옮긴다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 화면과 포트를 한 번에 옮긴다 | 바뀌는 파일이 너무 많아 검토와 원인 찾기가 어렵다. 포트는 공유 작업의 화면 없는 세션 설계가 따로 필요하다 |
| Android는 `ViewJSON`과 손 핸들을 유지한다 | 웹과 Android가 화면 계약을 다른 길로 받아, 계약을 고칠 때 손 인코더·디코더를 계속 맞춰야 한다 |
| Kotlin 디코더를 생성 타입에 맞춰 새로 짠다 | Compose 쪽 모델과 테스트 158개를 함께 바꿔야 한다. 같은 JSON을 읽는 지금 디코더를 두고 동등성을 Swift 테스트로 지키는 편이 바뀌는 곳이 적다 |
| 생성된 Kotlin을 손으로 고쳐 쓴다 | 생성기 버그(포트 둘 이상, case 이름이 타입을 가림)가 원인이므로 라이브러리를 고쳐 0.3.1로 올렸다 |

#### 결과

- 얻는 것: Swift 계약을 고치면 Android Kotlin 모델도 함께 바뀐다. 손 핸들 5개, 화면 인코더, `BridgedScreen`·`AndroidScreenSlot`이 사라진다. 화면 트리·자리·액션 전달을 라이브러리가 맡는다.
- 비용: Kotlin 디코더가 생성 모델을 한 번 JSON으로 되돌려 읽는다. Android의 org.json은 null 값을 문자열 `"null"`로 읽어 null 키를 빼야 한다. 4-2 전까지 JNI(채널)와 swift-java(포트)가 함께 있다.

#### 관련

ADR-0023, ADR-0024, carti-RIBs-Swift 0.3.1(#75, #76), #364
