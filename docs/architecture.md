# 구조 규칙

core·플랫폼 코드를 어디에 두고 무엇을 무엇에 기대게 하는지 정한다. 결정의 이유는 ADR에 있고, 여기는 지켜야 할 규칙만 적는다. 기계로 볼 수 있는 규칙은 `bash Scripts/check-architecture.sh`가 CI에서 막는다.

- 근거: [ADR-0015](adr/ADR-0015-mobile-feature-modules-per-issue.md)(피처 단위 모듈), [ADR-0017](adr/ADR-0017-core-archive-settings-features-data-module.md)(보관함·설정 피처와 데이터 모듈), [ADR-0029](adr/ADR-0029-core-microfeature-clean-architecture.md)(µFeature × 클린 아키텍처), PR #195(구조 정리)
- 이전 중이다: 0절이 목표 구조이고, 1·2절은 아직 남아 있는 옛 배치(ADR-0018)다. 순서는 [이전 계획](planning/clean-architecture-migration-plan.md)을 따른다.

## 0. 목표 구조 (ADR-0029)

| 위치 | 계층 | 모듈 |
|---|---|---|
| `core/Features/<화면>` | Presentation | `Feature<화면>Interface`(Buildable·Listener, 화면 계약 `ViewState`·`ViewAction`·`Slot`), `Feature<화면>`, `Feature<화면>Testing`, `Feature<화면>Tests`. 터미널 명령 모듈도 여기 |
| `core/Features/Common` | Presentation | `PresentationCommon`: 두 화면 이상이 쓰는 표시 코드(`ViewJSON` 등) |
| `core/Core/Domain/<영역>` | Domain | `<영역>Domain`: Entity, UseCase(+Impl), Repository 프로토콜, 도메인 오류, 의존 프로토콜 |
| `core/Core/Data/<영역>` | Data | `<영역>Data`: `RepositoryImpl`, DataSource 프로토콜, DTO, DTO→Entity 변환 |
| `core/Core/Infrastructure/<영역·기술>` | Infrastructure | `<영역>Infrastructure`(DataSource 구현), 기술 모듈(`NetworkInfrastructure` 등, 플랫폼 포트) |
| `core/Core/Testing/<영역>` | — | `<영역>Testing`: UseCase Stub·Spy, Repository·DataSource Fake, 샘플 Entity |
| `core/App` | Composition Root | `GrepAppRoot`: 구현체를 만들어 화면에 UseCase로 넘긴다 |

import 허용:

| 모듈 | 가져올 수 있는 것 |
|---|---|
| `Feature<화면>Interface` | `RIBs`, 쓰는 영역의 `<영역>Domain`, 자식 화면 Interface |
| `Feature<화면>`·명령 모듈 | 위 + 자기 Interface, `PresentationCommon` |
| `PresentationCommon` | `<영역>Domain` |
| `<영역>Domain` | 다른 `<영역>Domain`(한 방향). Foundation·플랫폼 프레임워크 금지 |
| `<영역>Data` | 자기 `<영역>Domain` |
| `<영역>Infrastructure` | 자기 `<영역>Data`·`<영역>Domain`, 기술 Infrastructure |
| `GrepAppRoot` | 전부 |
| `Feature<화면>Tests` | 자기 화면, 다른 모듈의 `Testing`. `<영역>Data`·`<영역>Infrastructure` 금지 |

- 화면 동작마다 UseCase 하나를 둔다. 화면은 UseCase와 Entity만 안다.
- Foundation은 Infrastructure에서만 가져온다.
- 새 코드는 목표 구조에 둔다. 들어갈 목표 모듈이 아직 없으면 이전 계획의 해당 단계를 먼저 한다.
- 표는 `check-architecture.sh`가 검사한다. 옛 배치에 남은 위반은 스크립트의 `IMPORT_BASELINE`에 파일별로 적혀 있고, 새 위반은 바로 실패한다. 목록에는 더하지 않는다. 위반을 치운 PR에서 그 줄도 지운다(남겨 두면 실패한다).

## 1. core 패키지 배치 (옛 배치)

| 패키지 | 담는 것 |
|---|---|
| `core/Core` | `GrepDomain`(값·규칙·Repository 계약, 화면 계약 `ViewJSON`), `GrepCore`(플랫폼 포트), `GrepData`(서버 API 클라이언트), `GrepCoreTesting` |
| `core/Features/<피처>` | 피처 하나. `LoggedOut`·`Terminal`·`Archive`·`Settings`·`LoggedIn` |
| `core/App` | 조립. Root RIB과 Repository 구현을 Interactor에 넣는 일 |

## 2. 피처 안 배치 (옛 배치)

- `Shared/Domain`: 그 피처의 값과 Repository 계약. `GrepData`를 가져오지 않는다.
- `Shared/Data`: Repository 구현과 그 피처만 쓰는 API.
- `Shared/Testing`: 그 피처의 가짜 구현.
- `Interface`: 화면 계약. `<피처>Interface.swift`에 `<피처>ViewState`·`<피처>ViewAction`(자식 자리가 있으면 `<피처>Slot`)을 둔다. bridge-gen 규칙을 따른다(ADR-0023). `GrepData`를 가져오지 않는다.
- `<피처>Main/{Sources/RIBs, Testing, Tests}`: RIB.
- 터미널은 화면이 하나라 하위 모듈이 RIB이 아니라 명령 모듈이다: `TerminalSave`·`TerminalBrowse`·`TerminalHandoff`·`TerminalCollections`·`TerminalConnections`. 명령 모듈은 `TerminalContext`로 터미널 RIB을 쓴다.

## 3. 코드 규칙

1. RIB 역할마다 파일 하나다(`XBuilder`·`XInteractor`·`XRouter`).
2. Interactor는 Repository와 `TerminalContext`만 알고, API 클라이언트(`…API`)를 직접 부르지 않는다.
3. 플랫폼(iOS·Android·웹)은 HTTP 요청을 직접 만들지 않고 core 클라이언트를 쓴다. 플랫폼은 `HTTPTransport` 포트만 구현한다. 웹과 Android는 포트를 앱 채널의 셸(TS·Kotlin)로 구현한다(ADR-0024, ADR-0026).
4. 화면 계약은 core `Interface`의 Swift 타입 한 벌이다. 웹과 Android는 bridge-gen이 만든 코덱과 TS·Kotlin 타입(`Scripts/bridge-gen.sh`)으로 앱 채널에서 받는다(ADR-0023, ADR-0025). 화면 문구에 들어가는 정책 숫자는 core `TerminalLimits`에서 받는다. 플랫폼에 다시 적지 않는다.
5. 새 기능은 기존 Interactor에 확장으로 덧붙이지 않고, 해당 피처나 새 모듈에 둔다.
6. 소스 파일은 800줄을 넘기지 않는다(테스트·생성 파일 제외).
7. 플랫폼은 Repository 구현(`…RepositoryImpl`)을 만들지 않고 `GrepAppRoot`의 조립 함수로 받는다(ADR-0029 결정 9).
   - 앱 트리를 띄운 앱의 트리 밖 화면(설정 › 휴지통, 맥 두더지 저장)은 `PlatformServices.make…Repository()`를 쓴다. 트리와 같은 `ObservedTransport`를 지나야 서버에 닿지 못한 것이 `연결 끊김`(COM-010)에 잡힌다.
   - 앱 트리를 띄우지 않는 진입점(iOS 공유 확장·공유 대기열, Android 공유 세션)은 `ShareSaveAssembly`를 쓴다.
8. 플랫폼 제품 코드는 `…Testing`을 가져오지 않는다. iOS `Example` 앱과 Android 데모 라이브러리(`GrepBridgeDemo`, ADR-AND-033)만 쓴다.

## 4. 기계 검사

`Scripts/check-architecture.sh`가 보는 것. 예외는 스크립트 안 목록에 이유와 함께 둔다.

| 검사 | 규칙 |
|---|---|
| 소스 파일 800줄 초과 | 3절 6 |
| 한 파일에 Builder·Interactor·Router 중 둘 이상 | 3절 1 |
| `ios/`·`mac/`·`android/swift/Sources`·`web/Sources`에서 `HTTPRequest(` 직접 생성 | 3절 3 |
| `core/`의 import가 허용 표를 벗어남(`IMPORT_BASELINE` 제외) | 0절 |
| `IMPORT_BASELINE`에 이미 치운 위반이 남음 | 0절 |
| 플랫폼 제품 코드의 `GrepData`·`<영역>Data` import | 3절 7 |
| 플랫폼 제품 코드의 `…Testing` import | 3절 8 |

3절 2·4·5는 리뷰에서 본다.

## 5. 작업 단위

RIB 단위가 아니라 모듈(타깃) 단위로 나누고, 계약을 바꾸는 일은 따로 떼어 먼저 끝낸다. RIB은 너무 굵고(터미널 RIB 하나 아래 명령 모듈이 다섯), 기능 하나는 여러 모듈을 지나기 때문이다.

1. **계약 작업**(혼자, 먼저): core `TerminalDomain` 줄 case·값, `ViewJSON` 인코드·디코드를 고치고 `bash Scripts/bridge-gen.sh`로 웹 생성물을 다시 만든다. 작게 만들어 먼저 머지한다.
2. **모듈 작업**(동시에): 작업 하나가 모듈 하나의 `Sources`와 그 테스트만 고친다.
   - core: 명령 모듈, `<피처>Main`, `Shared/Data`
   - 웹: `web/features/<피처>/…`
   - iOS: `ios/Features/<피처>/Adapter`·`UI`
   - Android: `android/feature/<피처>/adapter`·`ui`
3. **확인**: 각 작업은 자기 패키지 테스트로 끝내고, 합친 뒤 CI가 전체를 본다.

예: `태그 붙이기` 명령을 더할 때 #1 계약(`Line.tagsAdded`, `ViewJSON`, bridge-gen 생성물)이 머지되면 #2 `TerminalCollections`, #3 웹 `lines/tags.tsx`, #4 iOS 매퍼·뷰, #5 Android 디코더·Compose를 동시에 한다.

규칙:

- 고치는 모듈은 하나다. `Sources`가 둘 이상이면 계약 작업과 나머지로 쪼갠다.
- 들어갈 모듈이 없으면 새 모듈부터 만든다.
- PR 하나로 리뷰할 크기(대략 400줄 안쪽)이고, 그 모듈 테스트가 통과하면 끝이다.
- 두 모듈에 걸친 몇 줄짜리 수정은 나누지 않는다.
- 이슈 본문과 갈래 핸드오프 문서에 **모듈** 칸을 두고 고칠 모듈(새 기능이면 놓을 모듈)을 적는다.
