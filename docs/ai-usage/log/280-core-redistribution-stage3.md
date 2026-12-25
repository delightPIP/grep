# 2026-12-26 · 공유 코어 재배치 마무리(ADR-0029 3단계)

- 작성자: kiseok
- 이슈·PR: 없음(ADR-0029 이전 계획 3단계)
- 커밋: a742a3c, 6ce2e37, 2c0beef, efdb201(리베이스하면 바뀐다)

> **요약** `GrepDomain`·`GrepCore`·`GrepCoreTesting`을 없애고 값은 영역 Domain, 포트는 Infrastructure, 표시 코드는 `PresentationCommon`, 대역은 영역·기술별 Testing으로 옮겼다. 범위와 차례는 사람이 정했다. import 허용 표를 네 곳 고친 것(ADR-0034)은 AI가 제안한 상태다.

## 사용 도구

Claude Code(Opus 5.6), `superpowers:test-driven-development`·`apple-dev:microfeature-clean-architecture` 스킬, `swift test`, `tuist`·`xcodebuild`, bridge-gen, Orca(코디네이터가 맡긴 작업).

## 요청

구조 감사 보고서의 우선순위 2번(ADR-0029 3단계 완료)을 TDD로 구현하고 로컬 커밋까지 한다. 푸시와 PR은 하지 않는다. 4단계(UseCase)와 5단계(DataSource·DTO)는 건드리지 않는다.

## AI 산출물

- Domain: `AuthDomain`, `CommonDomain`, `TerminalDomain`을 `core/Core`에 만들고 `GrepDomain`의 파일 29개를 영역별로 옮겼다. 터미널 `Shared`를 없애고 줄 상태는 `FeatureTerminalInterface`로 옮겼다
- Infrastructure: 포트 10개 파일을 `Auth`·`Clipboard`·`File`·`History`·`Item`·`Network`·`Time`으로 나눴다. `startTask`는 `PresentationCommon`으로, 로그인 결과 값과 `DroppedFile`은 Domain으로 갔다
- Testing: 포트 대역을 `AuthTesting`·`ClipboardTesting`·`FileTesting`·`HistoryTesting`·`NetworkTesting`·`TimeTesting`으로, 부모 Router 대역을 `PresentationCommonTesting`으로 나눴다
- 재수출(`@_exported import GrepDomain`)을 지우고 core·iOS·맥·Android·웹 Swift 파일의 import와 매니페스트를 실제로 쓰는 모듈로 맞췄다
- `Scripts/check-architecture.sh`: `core/`의 파일 자리를 검사한다. `GrepDomain` 특례를 뺐다. `IMPORT_BASELINE`은 파일 100개·162건에서 65개·150건이 됐다
- 문서: ADR-0034(제안), 구조 규칙 0~2·4·5절, 이전 계획

동작과 화면 계약은 바꾸지 않았다. bridge-gen이 만든 TS·Kotlin은 그대로이고, Swift 코덱은 import만 바뀌었다.

## 사람의 판단

- 작업 범위, 단계 차례, 푸시하지 않는 것은 사용자가 정했다
- 아래는 AI가 정했고 사람이 아직 확인하지 않았다
  - ADR-0034: 허용 표를 네 곳 고친 것과 `CommonDomain`
  - 요청의 `ArchiveDomain`·`SettingsDomain` 대신 이미 있던 이름 `SearchDomain`(#394)·`AccountDomain`(#395)을 쓴 것
  - `GrepCoreTesting`까지 나눈 것. 요청에는 없지만 이전 계획 3단계에 들어 있다
  - `AuthInfrastructure`·`ItemInfrastructure`를 기술이 아니라 업무 영역 Infrastructure로 본 것

## 검증

- 구조 검사: 새 규칙을 먼저 넣고 실패하는 것을 본 뒤 파일을 옮겼다. 레포 복제본에 26가지 import를 심어, 막아야 할 것은 막고 허용할 것은 통과시키는지 확인했다
- core 패키지 9개 `swift test` 527건이 통과했다. 옮기기 전 520건에 `ObservedTransport`·`AuthService`·`FilePort` 테스트 7건을 더했다. 기존 테스트의 기대값은 고치지 않았다
- `android/swift` 호스트 테스트 17건, iOS 전체 테스트 331건, 맥 `GrepMacPlatform` 62건·`FeatureMacMole` 19건이 통과했다
- iOS 앱과 Example 앱 3개, 맥 앱이 빌드됐다
- `bridge-gen.sh --check`, `check-architecture.sh`, `check-docs.sh`, `check-policy-acceptance.sh`가 통과했다

## 검증하지 못한 것

1. 웹 Wasm 빌드: 이 맥에 swift.org 6.4.2 툴체인과 Wasm SDK가 없다. 대신 웹 화면 타깃 5개를 호스트에서 빌드하고, `GrepWeb`은 `JavaScriptEventLoop`만 빈 모듈로 바꿔 타입 검사했다. CI의 웹 잡에서 확인한다
2. Android `.so` 교차 빌드와 Gradle: Android SDK·NDK가 없다. JNI 파일은 옮긴 모듈의 타입을 쓰지 않는 것만 확인했다. CI의 Android 잡에서 확인한다
3. Linux의 core 테스트: CI의 core 잡에서 확인한다
4. 앱을 띄워 화면을 보지는 않았다

## AI의 오류와 정정

1. `GrepDomain`을 나눈 커밋(6ce2e37)에서 iOS 테스트 타깃이 빌드되지 않았다. 앱 빌드만 돌려서 놓쳤고, `TrashPageOutcome`이 `ItemDomain`과 어댑터에 모두 있어 이름이 겹친 것이 원인이었다. 전체 iOS 테스트를 돌려 찾았고 efdb201에서 고쳤다. 6ce2e37과 2c0beef만 꺼내면 iOS 테스트가 빌드되지 않는다
2. 화면 테스트의 포트 import가 새 모듈 이름 때문에 예외 39건으로 더 잡혔다. 전에는 `GrepCore`로 허용하던 것이라, 검사가 업무 영역 Infrastructure만 막도록 고쳤다(ADR-0034 결정 5)
3. 매니페스트를 고치던 임시 도구가 `ios/Project.swift`의 `adapterTarget` 함수를 지웠다. 변경을 확인하다 찾아 되살렸다

## 발견 사항

1. 예외 건수는 162건에서 150건으로 12건만 줄었다. `GrepCore` 82건은 모두 없어졌지만, 포트를 실제로 쓰는 파일은 포트 모듈마다 한 건씩 적힌다. `GrepCore`를 가져오던 화면 파일 50개 가운데 포트를 실제로 쓰는 11개만 남았다. 나머지는 4단계(UseCase)와 5단계(DataSource)에서 없어진다
2. `docs/policies/desktop/DSK-001`과 `docs/policies/common/COM-010`의 구현 경로가 예전 재배치 때부터 맞지 않는다. 정책 문서라 이번에 고치지 않았다

## 근거 링크

- 설계: [ADR-0029](../../adr/ADR-0029-core-microfeature-clean-architecture.md) 결정 4·7·8·10, [ADR-0034](../../adr/ADR-0034-import-table-adjustments.md)
- 계획: [이전 계획](../../planning/clean-architecture-migration-plan.md)
