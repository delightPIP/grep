# 2026-12-26 · import 허용 표 검사, 플랫폼 Repository 조립 정리, Android 테스트 대역 분리

- 작성자: kiseok
- 이슈·PR: 없음(ADR-0029 이전 계획 6단계 앞당김)
- 커밋: e5f06ce, 6d83cc0, 23f6490, d90e7d2(리베이스하면 바뀐다)

> **요약** 구조 검사에 ADR-0029의 import 허용 표 전체를 넣고, 아직 남은 위반 162건은 예외 목록으로 묶었다. 플랫폼 6곳이 직접 만들던 Repository를 `GrepAppRoot`의 조립 함수로 모았고, Android 제품 라이브러리에서 테스트 대역을 뺐다. 범위와 차례는 사람이 정했고, 데모 라이브러리를 나누는 방식(ADR-AND-033)은 AI가 제안한 상태다.

## 사용 도구

Claude Code(Opus 5.6), `superpowers:test-driven-development`·`apple-dev:microfeature-clean-architecture` 스킬, `swift test`, `tuist`·`xcodebuild`, Gradle 9.7.1, Orca(코디네이터가 맡긴 작업).

## 요청

구조 감사 보고서의 우선순위 1번(구조 검사 강화)과 5번(App 밖 조립 정리, Android 테스트 대역 분리)을 TDD로 구현하고 로컬 커밋까지 한다. 푸시와 PR은 하지 않는다. 이전 계획 3~5단계(포트 이동, UseCase, DataSource·DTO)는 건드리지 않는다.

## AI 산출물

- `Scripts/check-architecture.sh`: `core/`의 import를 계층별 허용 표와 대조한다. 기존 위반은 `IMPORT_BASELINE`(파일 100개, 162건)에 파일·모듈 단위로 적었다. 새 위반도, 이미 치웠는데 목록에 남은 줄도 실패한다. 플랫폼 제품 코드의 `<영역>Data`·`…Testing` import와 `mac/`의 `HTTPRequest(`도 막는다
- 매니페스트: 선언 없이 쓰던 core 모듈 의존 14건을 `Core`·`LoggedIn`·`Terminal`·`App`의 `Package.swift`에 적었다
- `GrepAppRoot` 조립 함수: 앱 트리를 띄운 앱은 `PlatformServices.makeTrashRepository()`·`makeSaveRepository()`, 앱 트리가 없는 공유 확장·공유 대기열·Android 공유 세션은 `ShareSaveAssembly`를 쓴다
- Android: 데모 조립 5개 파일과 JNI 시작 함수를 `GrepBridgeDemo`로 옮기고 Gradle 모듈 `:bridge-demo`를 더했다. `check-apk-libs.sh`는 APK에 공유 코어가 정확히 하나인지 본다
- 문서: ADR-AND-033(제안), 구조 규칙 0·3·4절, 이전 계획, `android/README.md`

### 바뀐 동작

- 설정 › 휴지통(iOS·맥)과 맥 두더지 저장이 서버에 닿지 못하면 터미널 상태줄에 `연결 끊김`이 켜지고, 다시 닿으면 꺼진다(COM-010 규칙 3·4). 전에는 관찰되지 않는 전송을 써서 빠져 있었다

## 사람의 판단

- 작업 범위, 단계 차례(6단계를 앞당기고 3~5단계는 미룸), 예외 목록을 두는 방식은 사용자가 정했다
- 아래는 AI가 정했고 사람이 아직 확인하지 않았다
  - ADR-AND-033: 데모 라이브러리를 따로 두고 앱마다 하나만 싣는 방식
  - 맥 두더지 저장도 관찰되는 전송을 지나게 한 것(요청은 휴지통을 예로 들었다)
  - 공유 확장도 예외 없이 `GrepAppRoot`로 조립한 것. 확장 실행 파일이 2.74MB에서 4.32MB로 커졌다(Release, 시뮬레이터 arm64)

## 검증

- 구조 검사: 레포 복제본에 위반을 심어 확인했다. 옛 스크립트는 심은 34건을 모두 놓쳤다. 새 스크립트는 막아야 할 것을 막고 허용할 것은 통과시켰고(59건), 원복하면 통과했다
- 조립: 관찰되지 않는 전송으로 되돌리면 새 테스트 4건 중 3건이 실패하는 것을 봤다
- core 패키지 8개 `swift test` 490건, `android/swift` 17건이 통과했다
- iOS·맥 앱 빌드, iOS 전체 테스트, 맥 `GrepMacPlatform`·`FeatureMacMole` 테스트가 통과했다
- 맥에서 빌드한 `GrepBridge` 라이브러리의 심볼에서 테스트 대역과 데모 코드가 0개다(전에는 `FeatureTerminalTesting`만 125개)
- `check-apk-libs.sh`: 가짜 APK 5종 중 3종이 고치기 전에 실패하고, 고친 뒤 모두 통과했다
- `check-architecture.sh`, `check-docs.sh`, `check-policy-acceptance.sh`가 통과했다

## 검증하지 못한 것

1. 이 맥에는 Android SDK·NDK와 Swift Android SDK가 없다. `.so` 교차 빌드, `./gradlew test assembleDebug`, 실제 APK 검사, 데모 앱 실행은 하지 못했다. CI의 Android 잡에서 확인한다
2. 대신 한 것: 가짜 `swift`로 Gradle 복사 작업을 실행해 `.so`가 맞는 폴더로 가는 것을 봤다. JNI Swift 파일은 OpenJDK의 `jni.h`로 타입 검사했다. Kotlin은 `android` 패키지가 없어 끝까지 컴파일하지 못했고, 고치기 전과 오류가 같은 것만 봤다
3. 실제 기기에서 네트워크를 끊고 휴지통·두더지 저장을 했을 때 상태줄이 바뀌는 것은 보지 않았다

## AI의 오류와 정정

1. Gradle 작업을 `tasks.register`·`tasks.named` 블록 안에서 등록해 설정 단계에서 실패했다. 실제로 돌려 보고 블록 밖으로 옮겼다
2. 새 조립 테스트가 연결 알림 요청에 먼저 응답하지 않아 멈췄다. 준비 단계에서 응답하도록 고쳤다

## 발견 사항

1. 보관함과 설정 Repository(`RootComponent`)는 아직 관찰되지 않는 전송을 쓴다. 보관함·설정 화면에서 난 끊김은 상태줄에 잡히지 않는다. 이번 요청 밖이라 고치지 않았다
2. SwiftPM의 `--explicit-target-dependency-import-check error`는 이 툴체인(Swift 6.4)에서 선언 없는 import를 하나도 잡지 못했다. CI에는 이 검사가 없다

## 근거 링크

- 설계: [ADR-0029](../../adr/ADR-0029-core-microfeature-clean-architecture.md) 결정 9·10, [ADR-AND-033](../../adr/android/ADR-AND-033-demo-swift-library.md)
- 정책: [COM-010](../../policies/common/COM-010-server-unreachable.md) 규칙 3·4
- 계획: [이전 계획](../../planning/clean-architecture-migration-plan.md)
