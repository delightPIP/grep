# 구조 규칙

core·플랫폼 코드를 어디에 두고 무엇을 무엇에 기대게 하는지 정한다. 결정의 이유는 ADR에 있고, 여기는 지켜야 할 규칙만 적는다. 기계로 볼 수 있는 규칙은 `bash Scripts/check-architecture.sh`가 CI에서 막는다.

- 근거: [ADR-0015](adr/ADR-0015-mobile-feature-modules-per-issue.md)(피처 단위 모듈), [ADR-0017](adr/ADR-0017-core-archive-settings-features-data-module.md)(보관함·설정 피처와 데이터 모듈), [ADR-0029](adr/ADR-0029-core-microfeature-clean-architecture.md)(µFeature × 클린 아키텍처), [ADR-0034](adr/ADR-0034-import-table-adjustments.md)(import 표 조정, 제안), [ADR-0035](adr/ADR-0035-access-token-provider-in-repositories.md)(접근 토큰을 받는 자리, 제안), [ADR-0036](adr/ADR-0036-remote-data-source-dto.md)(DataSource·DTO와 `RemoteAPI`, 제안), PR #195(구조 정리)
- core는 모두 0절의 구조를 따른다. 옮긴 순서는 [이전 계획](planning/clean-architecture-migration-plan.md)에 있다.

## 0. 구조 (ADR-0029)

| 위치 | 계층 | 모듈 |
|---|---|---|
| `core/Features/<화면>` | Presentation | `Feature<화면>Interface`(Buildable·Listener, 화면 계약 `ViewState`·`ViewAction`·`Slot`), `Feature<화면>`, `Feature<화면>Testing`, `Feature<화면>Tests`. 터미널 명령 모듈도 여기 |
| `core/Features/Common` | Presentation | `PresentationCommon`: 두 화면 이상이 쓰는 표시 코드(`ViewJSON`, `ItemRowText`, `startTask`). 대역은 `PresentationCommonTesting` |
| `core/Core/Domain/<영역>` | Domain | `<영역>Domain`: Entity, UseCase(+Impl), Repository 프로토콜, 도메인 오류, 의존 프로토콜 |
| `core/Core/Data/<영역>` | Data | `<영역>Data`: `RepositoryImpl`, DataSource 프로토콜, DTO, DTO→Entity 변환. 여러 영역이 함께 쓰는 DTO와 원격 오류(`RemoteDataSourceError`)는 `CommonData` |
| `core/Core/Infrastructure/<영역·기술>` | Infrastructure | `<영역>Infrastructure`(DataSource 구현, 그 영역의 플랫폼 포트), 기술 모듈(`NetworkInfrastructure` 등, 플랫폼 포트) |
| `core/Core/Testing/<영역·기술>` | — | `<영역>Testing`: UseCase Stub·Spy, Repository·DataSource Fake, 샘플 Entity. `<기술>Testing`: 포트 Fake |
| `core/App` | Composition Root | `GrepAppRoot`: 구현체를 만들어 화면에 UseCase로 넘긴다. 로그인 세션을 Repository의 토큰 공급(`AccessTokenProvider`)에 연결한다 |

import 허용:

| 모듈 | 가져올 수 있는 것 |
|---|---|
| `Feature<화면>Interface` | `RIBs`, 쓰는 영역의 `<영역>Domain`, 자식 화면 Interface, `PresentationCommon` |
| `Feature<화면>`·명령 모듈 | 위 + 자기 Interface |
| `PresentationCommon` | `RIBs`, `RIBsChannel`(`ViewJSON`을 글로 쓰고 읽는 `JSONValue`), `<영역>Domain` |
| `<영역>Domain` | 다른 `<영역>Domain`(한 방향). Foundation·플랫폼 프레임워크 금지 |
| `<영역>Data` | 자기 `<영역>Domain`, 자기 Domain이 가져오는 다른 `<영역>Domain`, `CommonData`. Foundation 금지 |
| `CommonData` | `<영역>Domain` |
| `<영역>Infrastructure`·기술 Infrastructure | 자기 `<영역>Data`·`<영역>Domain`, `CommonData`·`CommonDomain`, 기술 Infrastructure, `RIBsChannel`(포트 계약 `ShellProvided`·`ShellCallError`), Foundation |
| `GrepAppRoot` | 전부 |
| `Feature<화면>Tests`·`Feature<화면>Testing` | 자기 화면, 화면 Interface, `<영역>Domain`, 다른 모듈의 `Testing`. Data와 Infrastructure(포트 포함) 금지 |

- 화면 동작마다 UseCase 하나를 둔다. 화면은 UseCase와 Entity만 안다. 이름은 `<동작><대상>UseCase`이고 메서드는 `execute` 하나다. 구현은 같은 모듈의 `…UseCaseImpl`이다.
- 업무가 플랫폼 기능(클립보드, 파일, 기록, 대기, 기기 날짜, 임의 키)을 쓰면 그 영역 Domain에 필요한 만큼만 의존 프로토콜(`HandoffClipboard`, `DroppedFileStore`, `TerminalHistoryStorage`, `PollTimer`, `DeviceCalendar`, `SaveKeySource` 등)을 두고, 그 영역 Infrastructure가 포트로 구현한다.
- 접근 토큰은 `NetworkInfrastructure`의 `RemoteAPI`만 다룬다. 화면·Domain·Data에는 토큰 인자를 두지 않는다. 세션이 없으면 요청하지 않고 만료 결과를 돌려준다(ADR-0035, ADR-0036).
- Foundation은 Infrastructure에서만 가져온다.
- 표는 `check-architecture.sh`가 검사한다. 예외 목록 `IMPORT_BASELINE`은 비어 있다. 예외를 더하려면 이유와 치우는 때를 ADR에 남긴다. 위반을 치운 PR에서 그 줄도 지운다(남겨 두면 실패한다).

업무 영역은 `core/Core/Domain` 폴더 이름과 같다: `Account`, `Auth`, `Bundle`, `Connection`, `Handoff`, `Item`, `Search`, `Terminal`(명령 해석). `Common`은 여러 영역이 함께 쓰는 결과 값(`CommandFailure`, `FetchOutcome`)과 날짜 값(`CalendarDay`, `ZonedInstant`)만 둔다. 기술은 `Clipboard`, `File`, `History`, `Network`, `Time`이다. 이름이 업무 영역에 있으면 영역 Infrastructure로 본다(`AuthInfrastructure`, `ItemInfrastructure`).

## 1. 서버 자료가 지나는 길 (ADR-0036)

```
HTTPTransport ─→ RemoteAPI ─→ <이름>RemoteDataSourceImpl ─→ <이름>RepositoryImpl ─→ UseCase ─→ 화면
  플랫폼 포트       토큰·JSON·오류    경로와 DTO                    DTO→Entity, 오류→결과
  Infrastructure   Infrastructure  Infrastructure            Data                  Domain    Presentation
```

- `<이름>RemoteDataSource` 프로토콜과 DTO는 `<영역>Data`에 둔다. 메서드는 DTO를 돌려주고 `RemoteDataSourceError`를 던진다. HTTP 상태 코드, 경로, 헤더 이름은 나오지 않는다.
- `<이름>RemoteDataSourceImpl`은 `<영역>Infrastructure`에 둔다. 경로와 메서드만 정하고 전송, 토큰, JSON 변환, 오류 분류는 `RemoteAPI`에 맡긴다.
- DTO는 서버 계약(`api/openapi.yaml`)의 모양 그대로다. 응답은 `Decodable`, 요청은 `Encodable`만 채택한다. Entity 변환은 DTO의 `toDomain()`에서 한다.
- Domain 타입은 `Codable`을 채택하지 않는다. 서버 값과 이름이 같은 enum의 원시 문자열은 화면 계약(bridge-gen)도 쓰므로 남긴다.
- 여러 요청을 한 계정으로 보내야 하면(여러 건 저장, 연결 끊김 알림 확인) DataSource의 `pinnedToCurrentAccount()`로 토큰을 한 번만 받는다.
- Data가 다른 영역의 자료를 함께 쓰면 그 영역의 Repository 프로토콜(Domain)을 받는다. 구현은 `GrepAppRoot`가 넣는다.
- Data 테스트는 `<영역>Testing`의 DataSource Fake로 변환과 오류를 본다. 요청 모양은 `Infrastructure/<영역>/Tests`에서 전송 Fake까지 이어 본다.

## 2. 피처 안 배치

- `Interface`: 화면 계약. `<피처>Interface.swift`에 `<피처>ViewState`·`<피처>ViewAction`(자식 자리가 있으면 `<피처>Slot`)을 둔다. bridge-gen 규칙을 따른다(ADR-0023).
- `<피처>Main/{Sources/RIBs, Testing, Tests}`(또는 피처 바로 아래 `Sources`·`Testing`·`Tests`): RIB.
- 터미널은 화면이 하나라 하위 모듈이 RIB이 아니라 명령 모듈이다: `TerminalSave`·`TerminalBrowse`·`TerminalHandoff`·`TerminalCollections`·`TerminalConnections`. 명령 모듈은 자기 UseCase 묶음(`TerminalUseCases`의 `save`·`browse` 등)만 받고, `TerminalCommandKit`의 `TerminalContext`로 터미널 RIB을 쓴다.
- 피처 안에 `Shared`를 두지 않는다. 업무 규칙은 `core/Core`, 화면 코드는 화면 모듈에 둔다.

## 3. 코드 규칙

1. RIB 역할마다 파일 하나다(`XBuilder`·`XInteractor`·`XRouter`).
2. Interactor와 명령 모듈은 UseCase와 `TerminalContext`만 안다. Repository, 플랫폼 포트, 접근 토큰을 다루지 않는다.
3. 플랫폼(iOS·Android·웹)은 HTTP 요청을 직접 만들지 않고 core 클라이언트를 쓴다. 플랫폼은 `HTTPTransport` 포트만 구현한다. 원격 구현이 있는 영역의 포트 파일은 `Infrastructure/<영역>/Sources/Port`에 둔다. bridge-gen이 그 폴더의 import를 생성 코덱에 옮기기 때문이다. 웹과 Android는 포트를 앱 채널의 셸(TS·Kotlin)로 구현한다(ADR-0024, ADR-0026).
4. 화면 계약은 core `Interface`의 Swift 타입 한 벌이다. 웹과 Android는 bridge-gen이 만든 코덱과 TS·Kotlin 타입(`Scripts/bridge-gen.sh`)으로 앱 채널에서 받는다(ADR-0023, ADR-0025). 화면 문구에 들어가는 정책 숫자는 core `TerminalLimits`에서 받는다. 플랫폼에 다시 적지 않는다.
5. 새 기능은 기존 Interactor에 확장으로 덧붙이지 않고, 해당 피처나 새 모듈에 둔다.
6. 소스 파일은 800줄을 넘기지 않는다(테스트·생성 파일 제외).
7. 플랫폼은 구현체(`…RepositoryImpl`·`…UseCaseImpl`)를 만들지 않고 `GrepAppRoot`의 조립 함수로 UseCase를 받는다(ADR-0029 결정 9).
   - 앱 트리를 띄운 앱의 트리 밖 화면(설정 › 휴지통, 맥 두더지 저장)은 `PlatformServices.make…UseCase()`를 쓴다. 트리와 같은 `ObservedTransport`를 지나야 서버에 닿지 못한 것이 `연결 끊김`(COM-010)에 잡힌다.
   - 앱 트리를 띄우지 않는 진입점(iOS 공유 확장·공유 대기열, Android 공유 세션)은 `ShareSaveAssembly.makeSession`으로 `ShareSaveSession`을 받는다. 계정 확인과 저장이 같은 토큰을 쓴다(COM-006).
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
| `core/`의 파일이 정한 자리 밖에 있음(`core/Core/<계층>/<영역>/Sources·Tests`, `core/Features/*/Shared` 금지) | 0절, 2절 |
| 플랫폼 제품 코드의 `<영역>Data` import | 3절 7 |
| 플랫폼 제품 코드의 `…Testing` import | 3절 8 |
| `core/Features`에 `…Repository` 이름이 나옴 | 3절 2 |
| `core/Features`·`core/Core/Domain`에 `accessToken` 이름이 나옴 | 0절, 3절 2 |
| `core/Core/Domain`에 `Codable`·`Decodable`·`Encodable`·`CodingKey`가 나옴 | 1절 |

3절 4·5는 리뷰에서 본다.

## 5. 작업 단위

RIB 단위가 아니라 모듈(타깃) 단위로 나누고, 계약을 바꾸는 일은 따로 떼어 먼저 끝낸다. RIB은 너무 굵고(터미널 RIB 하나 아래 명령 모듈이 다섯), 기능 하나는 여러 모듈을 지나기 때문이다.

1. **계약 작업**(혼자, 먼저): `FeatureTerminalInterface`의 줄 case·값(`Interface/View`)과 `ViewJSON` 인코드·디코드를 고치고 `bash Scripts/bridge-gen.sh`로 웹 생성물을 다시 만든다. 작게 만들어 먼저 머지한다.
2. **모듈 작업**(동시에): 작업 하나가 모듈 하나의 `Sources`와 그 테스트만 고친다.
   - core: 명령 모듈, `<피처>Main`, `<영역>Data`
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
