# 2026-12-26 · 화면을 UseCase로 바꾸고 접근 토큰을 화면에서 빼기(ADR-0029 4단계)

- 작성자: kiseok
- 이슈·PR: 없음(ADR-0029 이전 계획 4단계)
- 커밋: 이 파일을 더한 커밋과 바로 앞 커밋

> **요약** 화면 동작마다 UseCase를 두고(51개) 화면과 명령 모듈이 Repository·플랫폼 포트·접근 토큰을 모르게 했다. 토큰은 App이 로그인 세션을 Repository 구현에 연결해 넣는다. 범위는 사람이 정했다. 토큰을 받는 자리와 공유 저장을 묶는 방식(ADR-0035)은 AI가 제안한 상태다.

## 사용 도구

Claude Code(Opus 5.6), `superpowers:test-driven-development`·`apple-dev:microfeature-clean-architecture` 스킬, `swift test`, `tuist`·`xcodebuild`, bridge-gen, Orca(코디네이터가 맡긴 작업).

## 요청

구조 감사 보고서의 우선순위 3번(ADR-0029 4단계: UseCase와 토큰 분리)을 TDD로 구현하고 로컬 커밋까지 한다. 푸시와 PR은 하지 않는다. 5단계(DataSource 프로토콜, DTO와 Entity 분리)는 건드리지 않는다.

## AI 산출물

- Domain: 영역마다 UseCase 프로토콜과 `…UseCaseImpl`(Item 15, Search 10, Terminal 6, Bundle 5, Account·Auth·Handoff 4씩, Connection 3). 플랫폼 기능이 필요한 곳은 의존 프로토콜 7개(`AuthSession`, `HandoffClipboard`, `DroppedFileStore`, `ShareFailureSource`, `TerminalHistoryStorage`, `PollTimer`, `ServerReachability`)로 두고 영역 Infrastructure가 구현한다
- 토큰: `AccessTokenProvider`를 Repository 구현이 받는다. Repository 프로토콜·UseCase·화면에서 `accessToken` 인자를 지웠다(화면 코드 18개 파일 → 0개)
- 화면: LoggedOut·LoggedIn·Archive·Settings·Terminal과 명령 모듈 5개가 UseCase만 받는다. 터미널은 명령 모듈별 묶음 `TerminalUseCases`로 받는다
- 대역: `<영역>Testing`에 UseCase Stub, 화면 `Testing`에 Buildable Spy. 화면 테스트의 `<영역>Data` import 34건과 LoggedIn 테스트의 다른 화면 구현 import 4건이 0건이 됐다. 화면 테스트가 하던 HTTP까지의 확인은 Data 테스트와 `core/App` 통합 테스트로 옮겼다
- 조립과 플랫폼: `GrepAppRoot`가 Repository와 UseCase를 만든다. iOS·맥 휴지통, 맥 두더지 저장, iOS·Android 공유 저장이 UseCase를 받는다. 공유 저장은 토큰 하나에 묶인 `ShareSaveSession`을 쓴다. `DemoAuthService`와 Example의 가짜 전송은 UseCase 대역으로 바꿔 지웠다
- `Scripts/check-architecture.sh`: 화면 테스트의 포트 import를 막고, 화면의 `…Repository` 이름과 화면·Domain의 `accessToken` 이름을 막는 검사를 더했다. `IMPORT_BASELINE`은 파일 65개·150건에서 43개·68건이 됐다
- `Scripts/bridge-gen.sh`: 화면 계약이 포트를 가져오지 않게 되면서 생성 코덱의 import가 빠져, 포트 모듈을 `--extra-import`로 적었다. 생성된 TS·Kotlin은 그대로이고 Swift 코덱은 import 한 줄이 줄었다
- `Scripts/check-policy-acceptance.sh`: ACC-002 규칙 4 검사가 `core/App/Tests`를 읽는다. 확인하는 값은 그대로다
- 문서: ADR-0035(제안), 구조 규칙, 이전 계획

## 사람의 판단

- 작업 범위, UseCase를 두는 기준(동작마다 하나), 토큰을 App에서 연결하는 것, 푸시하지 않는 것은 사용자가 정했다
- 아래는 AI가 정했고 사람이 아직 확인하지 않았다
  - ADR-0035: 토큰을 전송이나 UseCase가 아니라 Repository 구현이 받는 것, `ShareSaveSession`
  - 화면 `Dependency`에 UseCase를 하나씩 적되 터미널만 묶음으로 받는 것
  - 화면 이름 검사 두 가지(`…Repository`, `accessToken`)를 구조 검사에 더한 것

## 동작이 달라진 곳

화면 계약과 서버 요청의 모양은 바꾸지 않았다. 다음은 달라졌다.

1. 명령 하나가 요청을 여러 번 보내면 토큰도 요청마다 받는다. 전에는 명령을 시작할 때 한 번 받았다. 여러 건 저장은 한 번 받은 토큰을 묶음 전체에 쓴다
2. 휴지통에서 되살린 뒤 자료 수를 다시 받을 때 토큰이 없으면 만료를 알린다. 전에는 조용히 끝났다. 서버가 세션 만료로 답할 때와 같은 처리(ACC-001 규칙 7)다

## 검증

- core와 Android는 테스트를 먼저 새 계약으로 바꿔 실패를 본 뒤 구현했다
- core 패키지 9개 `swift test` 653건이 통과했다. 바꾸기 전은 527건이다. 화면 테스트 가운데 이름이 없어진 58건은 같은 확인이 UseCase·Data·Infrastructure·앱 통합 테스트에 있는지 대조했다. 빠진 `GET /me` 응답 두 경우(만료가 아닌 401, 계약과 다른 본문)는 Data 테스트에 더했다
- `android/swift` 호스트 테스트 18건, iOS 전체 테스트 359건, 맥 `GrepMacPlatform` 65건·`FeatureMacMole` 20건이 통과했다
- iOS 앱과 Example 앱 3개, 맥 앱이 빌드됐다
- 웹 화면 타깃 4개를 호스트에서 빌드했다. `GrepWeb`은 호스트에서 빌드되지 않는 `JavaScriptEventLoop`만 빈 모듈로 바꿔 타입 검사했다
- `bridge-gen.sh --check`, `check-architecture.sh`, `check-docs.sh`, `check-policy-acceptance.sh`가 통과했다

## 검증하지 못한 것

1. 웹 Wasm 빌드: 이 맥에 swift.org 6.4.2 툴체인과 Wasm SDK가 없다. 위의 호스트 빌드와 타입 검사로 대신했다. CI의 웹 잡에서 확인한다
2. Android `.so` 교차 빌드와 Gradle: Android SDK·NDK가 없다. CI의 Android 잡에서 확인한다
3. Linux의 core 테스트: CI의 core 잡에서 확인한다
4. 앱을 띄워 화면을 보지는 않았다

## AI의 오류와 정정

1. 화면 `Interface`에서 포트 import를 지운 뒤 bridge-gen을 다시 돌리지 않아 Android 패키지가 빌드되지 않았다. 생성 코덱이 화면 계약의 import를 그대로 옮겨 쓰는 것이 원인이었다. `bridge-gen.sh`에 필요한 모듈을 적어 고쳤다
2. 플랫폼 코드(iOS·맥)는 구현과 테스트를 함께 고쳐, 새 테스트가 실패하는 것을 먼저 보지 못했다. 대신 구현을 일곱 군데 일부러 깨뜨려(계정 확인 삭제, 만료를 재시도로, 다른 파일 이름, 없는 번호를 되살림으로, 비운 건수 0, 맥 만료 무시, 맥 올리기 실패 무시) 테스트가 모두 실패하는지 확인했다. 이때 계정 확인을 지우면 테스트가 실패하지 않고 멈추는 것을 찾아, 바로 실패하도록 고쳤다
3. `모든 기기 로그아웃` 실패의 어설션을 LoggedIn 테스트에서 `core/App` 통합 테스트로 옮기면서 `check-policy-acceptance.sh`의 대상 폴더를 바꾸지 않아 ACC-002 규칙 4 검사가 실패했다. 어설션이 그대로인 것을 확인하고 규칙이 `core/App/Tests`를 읽게 했다
4. `CoreShareSaverTests`의 인자 값이 `@MainActor`에 묶여 iOS 테스트가 빌드되지 않았다. 테스트를 돌려 찾아 고쳤다

## 발견 사항

1. 3단계 뒤 iOS 터미널 Example의 `실제 입력` 시나리오가 빈 대역으로 답하고 있었다. 번호대로 답하는 UseCase 대역으로 되돌렸다
2. 남은 예외 68건은 모두 5단계 일이다. Data의 `GrepData`·`NetworkInfrastructure`·`TimeInfrastructure` 의존과 Domain·Data·화면의 Foundation이다

## 근거 링크

- 설계: [ADR-0029](../../adr/ADR-0029-core-microfeature-clean-architecture.md) 결정 3·5·9·10, [ADR-0034](../../adr/ADR-0034-import-table-adjustments.md) 결정 5, [ADR-0035](../../adr/ADR-0035-access-token-provider-in-repositories.md)
- 계획: [이전 계획](../../planning/clean-architecture-migration-plan.md)
