# Android 앱

공유 코어([`core/`](../core/Core/Package.swift)(패키지 여러 개: `Core`·`Features/*`·`App`))를 Swift Android SDK(6.4.2)로 `.so` 빌드하고 Kotlin/Compose에 연결한 Android 앱이다([ADR-0015](../docs/adr/ADR-0015-mobile-feature-modules-per-issue.md), 이슈 #79). 화면과 플랫폼 포트는 carti-RIBs-Swift 앱 채널로 잇는다([ADR-0025](../docs/adr/ADR-0025-android-app-channel-screens.md), [ADR-0026](../docs/adr/ADR-0026-android-ports-shell.md)).
피처 `demo` 앱은 하단 시나리오 바 대신 **시나리오 목록 화면 → 항목 선택 시 전체 화면으로 피처 표시 + 닫기(뒤로 가기) 복귀** 패턴을 따른다(iOS `Example` 앱과 통일).

## 구조

| 위치 | 내용 |
|---|---|
| `swift/Sources/GrepAndroidSupport` | 루트 화면(`HostRootScreen`) |
| `swift/Sources/FeatureXxxAndroid` | 피처의 Android 화면(뷰 계약을 따르는 `ChannelViewControllable`)과 뷰 팩토리 |
| `swift/Sources/GrepAndroid` | 전체 앱(`GrepAppController`), 공유 저장(`ShareSaver`) |
| `swift/Sources/GrepBridge` | JNI 진입점(`JNI.swift`), 앱 채널 화면 생성(`AppChannelScreens`), 포트 프록시(`ChannelPorts`), bridge-gen Swift 코덱(`Generated/`). 전체 앱의 `libGrepBridge.so` |
| `swift/Sources/GrepBridgeDemo` | 피처 데모(`FeatureDemoController`)와 JNI 시작 함수. 단독 실행 앱의 `libGrepBridgeDemo.so`. 테스트 대역(`…Testing`)은 여기서만 쓴다([ADR-AND-033](../docs/adr/android/ADR-AND-033-demo-swift-library.md)) |
| `bridge` | Kotlin 브리지(`SwiftBridge`, `RibActivity`, `AppChannel`), bridge-gen Kotlin 모델(`generated/`)과 플랫폼 포트 셸(`HttpUrlConnectionTransport`, `AndroidAuthPort`, `AndroidClipboardPort`, `AndroidFilePort`, `SharedPrefsHistoryStore`, `JsonShareFailureInbox`) |
| `bridge-demo` | 데모 `.so`와 시작 함수(`SwiftDemoBridge`). 로그아웃·터미널 `demo` 앱만 의존한다 |
| `feature/<피처>/ui` | 순수 Compose 뷰(`:bridge` 비의존) |
| `feature/<피처>/adapter` | 채널 화면 상태를 `:ui` 모델로 바꾸고 액션을 보냄 |
| `feature/<피처>/demo` | 해당 피처만 띄우는 단독 실행 앱 |
| `app` | 전체 앱(`MainActivity`) |

## 서버·로그인 설정

`android/local.properties`(커밋하지 않음)에 아래 값을 넣고 빌드한다. 값은 `web/.env.local`의 `VITE_SUPABASE_URL`·`VITE_SUPABASE_PUBLISHABLE_KEY`와 같다(브라우저에 노출해도 되는 공개 키). Gradle 속성(`-Pgrep.supabaseUrl=…`)으로 넘겨도 된다.

```properties
grep.apiBaseUrl=https://grep-l7kv.onrender.com
grep.supabaseUrl=https://<project-ref>.supabase.co
grep.supabasePublishableKey=<공개 키>
```

값이 없으면 빌드는 되지만 로그인 버튼은 `권한 거부`를 보이고, 서버 주소는 에뮬레이터의 로컬(`http://10.0.2.2:8080`)이다. 개발 중에는 `adb shell am start -n com.unwrap.grep/.MainActivity --es apiBaseUrl … --es supabaseUrl … --es supabaseAnonKey …`로 실행 때 바꿀 수 있다.

## 빌드와 테스트 (WSL Ubuntu / macOS / Linux)

```bash
# 1. Swift 호스트 단위 테스트
bash android/build-swift.sh test

# 2. Android .so 교차 빌드 (기본 arm64-v8a, 에뮬레이터는 x86_64)
bash android/build-swift.sh arm64-v8a

# 3. Android Gradle 단위 테스트 및 디버그 APK 빌드
cd android
./gradlew test
./gradlew :app:assembleDebug
./gradlew :feature:loggedout:demo:assembleDebug
./gradlew :feature:terminal:demo:assembleDebug
./gradlew :feature:loggedin:demo:assembleDebug
```
