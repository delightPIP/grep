# 구조 규칙

core·플랫폼 코드를 어디에 두고 무엇을 무엇에 기대게 하는지 정한다. 결정의 이유는 ADR에 있고, 여기는 지켜야 할 규칙만 적는다. 기계로 볼 수 있는 규칙은 `bash Scripts/check-architecture.sh`가 CI에서 막는다.

- 근거: [ADR-0015](adr/ADR-0015-mobile-feature-modules-per-issue.md)(피처 단위 모듈), [ADR-0017](adr/ADR-0017-core-archive-settings-features-data-module.md)(보관함·설정 피처와 데이터 모듈), [ADR-0018](adr/ADR-0018-core-packages-per-feature.md)(Core·피처·App 패키지), PR #195(구조 정리)

## 1. core 패키지 배치

| 패키지 | 담는 것 |
|---|---|
| `core/Core` | `GrepDomain`(값·규칙·Repository 계약, 화면 계약 `ViewJSON`), `GrepCore`(플랫폼 포트), `GrepData`(서버 API 클라이언트), `GrepCoreTesting` |
| `core/Features/<피처>` | 피처 하나. `LoggedOut`·`Terminal`·`Archive`·`Settings`·`LoggedIn` |
| `core/App` | 조립. Root RIB과 Repository 구현을 Interactor에 넣는 일 |

## 2. 피처 안 배치

- `Shared/Domain`: 그 피처의 값과 Repository 계약. `GrepData`를 가져오지 않는다.
- `Shared/Data`: Repository 구현과 그 피처만 쓰는 API.
- `Shared/Testing`: 그 피처의 가짜 구현.
- `Interface`: 화면 계약. `<피처>Interface.swift`에 `<피처>ViewState`·`<피처>ViewAction`(자식 자리가 있으면 `<피처>Slot`)을 둔다. bridge-gen 규칙을 따른다(ADR-0023). `GrepData`를 가져오지 않는다.
- `<피처>Main/{Sources/RIBs, Testing, Tests}`: RIB.
- 터미널은 화면이 하나라 하위 모듈이 RIB이 아니라 명령 모듈이다: `TerminalSave`·`TerminalBrowse`·`TerminalHandoff`·`TerminalCollections`·`TerminalConnections`. 명령 모듈은 `TerminalContext`로 터미널 RIB을 쓴다.

## 3. 코드 규칙

1. RIB 역할마다 파일 하나다(`XBuilder`·`XInteractor`·`XRouter`).
2. Interactor는 Repository와 `TerminalContext`만 알고, API 클라이언트(`…API`)를 직접 부르지 않는다.
   - 현재 예외: `LoggedInInteractor.swift`, `TerminalInteractor.swift`, `TerminalInteractor+History.swift`. 손댈 때 Repository로 옮긴다.
3. 플랫폼(iOS·Android·웹)은 HTTP 요청을 직접 만들지 않고 core 클라이언트를 쓴다. 플랫폼은 `HTTPTransport` 포트만 구현한다. 웹과 Android는 포트를 앱 채널의 셸(TS·Kotlin)로 구현한다(ADR-0024, ADR-0026).
4. 화면 계약은 core `Interface`의 Swift 타입 한 벌이다. 웹과 Android는 bridge-gen이 만든 코덱과 TS·Kotlin 타입(`Scripts/bridge-gen.sh`)으로 앱 채널에서 받는다(ADR-0023, ADR-0025). 화면 문구에 들어가는 정책 숫자는 core `TerminalLimits`에서 받는다. 플랫폼에 다시 적지 않는다.
5. 새 기능은 기존 Interactor에 확장으로 덧붙이지 않고, 해당 피처나 새 모듈에 둔다.
6. 소스 파일은 800줄을 넘기지 않는다(테스트·생성 파일 제외).

## 4. 기계 검사

`Scripts/check-architecture.sh`가 보는 것. 예외는 스크립트 안 목록에 이유와 함께 둔다.

| 검사 | 규칙 |
|---|---|
| 소스 파일 800줄 초과 | 3절 6 |
| 한 파일에 Builder·Interactor·Router 중 둘 이상 | 3절 1 |
| `ios/`·`android/swift/Sources`·`web/Sources`에서 `HTTPRequest(` 직접 생성 | 3절 3 |
| 피처 `Shared/Domain`·`Interface`의 `GrepData` import | 2절 |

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
