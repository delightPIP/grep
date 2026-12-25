### ADR-AND-033 Android 단독 실행 앱은 테스트 대역을 담은 Swift 라이브러리를 따로 싣는다
- 상태: 제안
- 날짜: 2026-12-26
- 영역: Android

> **요약** 전체 앱은 `libGrepBridge.so`, 로그아웃·터미널 단독 실행 앱은 `libGrepBridgeDemo.so`를 싣는다. 데모 조립과 테스트 대역은 데모 라이브러리에만 있다. 한 APK에는 둘 중 하나만 들어가고, CI가 APK를 열어 확인한다.

#### 배경

ADR-0015 결정 3의 `demo` 앱은 가짜 로그인·가짜 터미널로 피처 하나를 띄운다. 이 조립(`FeatureDemoController` 등 파일 5개와 진입점)이 제품 타깃 `GrepAndroid`에 있어서, 제품 `.so`가 `GrepCoreTesting`과 `Feature*Testing`까지 링크했다. 사용자가 받는 앱에 테스트 대역이 들어 있었다. [구조 규칙](../../architecture.md) 3절 8은 `Testing` 모듈을 플랫폼 제품 코드가 쓰지 못하게 하고, iOS `Example` 앱과 Android 데모 라이브러리에만 허용한다.

#### 결정

1. SwiftPM 타깃·동적 제품 `GrepBridgeDemo`를 두고 데모 조립, 테스트 대역 의존, 데모 JNI 시작 함수를 옮긴다. `GrepAndroid`와 `GrepBridge`는 `…Testing`에 의존하지 않는다.
2. `GrepBridgeDemo`는 `GrepBridge`를 정적으로 품는다. 그래서 한 앱에는 두 라이브러리 중 하나만 싣는다.
3. Gradle 모듈 `:bridge-demo`가 데모 `.so`와 `SwiftDemoBridge`를 가진다. 테스트 대역이 필요한 `demo` 앱만 의존하고, `libGrepBridge.so`는 패키징에서 뺀다. `:app`과 `:feature:loggedin:demo`는 `:bridge`만 쓴다.
4. `Scripts/check-apk-libs.sh`는 APK에 공유 코어가 정확히 하나인지, `Scripts/check-architecture.sh`는 제품 Swift 코드가 `…Testing`을 가져오지 않는지 본다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 제품 라이브러리에 그대로 두기 | 테스트 대역이 제품 APK에 들어간다 |
| 환경 변수나 컴파일 조건으로 데모 코드를 넣고 빼기 | `./gradlew assembleDebug` 한 번이 전체 앱과 데모 앱을 함께 만든다. 이름이 같은 `.so`를 다른 내용으로 두 번 빌드해야 하고, 빌드 폴더를 나누지 않으면 서로 덮는다 |
| 데모 라이브러리가 제품 `.so`를 동적으로 불러 쓰기 | 같은 패키지의 타깃 의존은 정적으로 링크된다. `GrepBridge`를 별도 패키지로 떼고 공유 코어까지 동적 제품으로 바꿔야 한다. 아니면 싱글턴과 타입이 두 벌이 된다 |

#### 결과

- 얻는 것: 제품 `.so`에 테스트 대역이 없다. 제품 코드가 다시 대역을 가져오면 CI가 막는다.
- 비용: `assembleDebug`가 Swift 라이브러리를 ABI마다 하나 더 링크한다. 데모 앱은 `SwiftBridge`를 처음 쓰기 전에 `SwiftDemoBridge`로 시작해야 한다. 순서가 틀리면 `libGrepBridge.so`를 찾지 못해 앱이 바로 꺼진다.

#### 관련

ADR-0015, ADR-0025, ADR-0026, ADR-0029
