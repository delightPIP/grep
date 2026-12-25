### ADR-0034 import 허용 표를 재배치에서 드러난 다섯 곳만 고치고, 여러 영역이 쓰는 결과 값은 `CommonDomain`에 둔다
- 상태: 제안
- 날짜: 2026-12-26
- 영역: 공통

> **요약** ADR-0029의 구조와 표는 그대로 둔다. 화면 계약이 `PresentationCommon`을, `PresentationCommon`이 RIBs를, Data가 자기 Domain이 쓰는 다른 Domain을, Infrastructure가 `RIBsChannel`을 가져올 수 있게 한다. 화면 테스트의 기술 포트 import는 UseCase를 넣을 때까지만 허용한다. 시그니처에 업무 값이 나오는 포트(`AuthService`, `ShareFailureInbox`)는 기술이 아니라 그 영역의 Infrastructure에 둔다.

#### 배경

ADR-0029 3단계에서 `GrepDomain`과 `GrepCore`를 영역·기술 모듈로 나눴다. 두 모듈이 모든 것을 재수출하던 동안에는 보이지 않던 의존이 드러났고, 허용 표나 ADR-0029의 배치와 맞지 않는 것이 있었다.

- 화면 계약은 `Interface`에 있다(ADR-0029 결정 2). 계약의 `ViewJSON`과 공용 행 표시 문구는 `PresentationCommon`에 있다(결정 8). 표는 `Interface`가 `PresentationCommon`을 가져오는 것을 막는다.
- 모든 화면의 Interactor가 `startTask`(활성 구간에 묶인 작업)를 쓴다. RIBs의 `Interactor`를 넓힌 코드라 Domain이나 Infrastructure에 둘 수 없다.
- 영역의 값이 다른 영역의 값을 담는다. 예: `SearchDomain`의 보관함 쪽은 `ItemSummary`를 담는다. `SearchData`가 응답을 이 값으로 바꾸려면 `ItemDomain`이 필요하다.
- `CommandFailure`(명령 실패 이유)와 `FetchOutcome`(읽기 결과)은 여섯 영역의 Repository 프로토콜이 함께 쓴다. 어느 한 영역의 말이 아니다.
- 플랫폼 포트 여섯 개(`AuthService`, `ClipboardPort`, `FilePort`, `HistoryStore`, `HTTPTransport`, `ShareFailureInbox`)는 `RIBsChannel`의 `ShellProvided`를 따르고, 포트 오류는 `ShellCallError`를 따른다. bridge-gen이 이 표시를 보고 웹·Android 채널 프록시를 만든다(ADR-0024, ADR-0026). ADR-0029 결정 7이 포트를 Infrastructure로 옮기라고 했지만 표에는 `RIBsChannel`이 없다.
- ADR-0029 결정 7은 포트를 기술 Infrastructure로 옮기라고 한다. 그런데 `AuthService`는 `AuthDomain`의 `AuthProvider`·`SignInResult`를, `ShareFailureInbox`는 `ItemDomain`의 `ShareFailureNotice`를 주고받는다. 기술 모듈은 업무 영역의 Domain을 가져올 수 없다.

#### 결정

1. `Feature<화면>Interface`는 `PresentationCommon`을 가져올 수 있다.
2. `PresentationCommon`은 `<영역>Domain`과 함께 `RIBs`도 가져올 수 있다.
3. `<영역>Data`는 자기 `<영역>Domain`이 이미 가져오는 다른 `<영역>Domain`도 가져올 수 있다. 검사기는 자기 Domain의 import를 읽어 판단하므로, Domain에 없는 의존을 Data가 새로 만들 수는 없다.
4. 여러 영역이 함께 쓰는 결과 값은 `CommonDomain`에 둔다. Entity와 업무 규칙은 두지 않는다.
5. 화면 테스트는 기술 Infrastructure(포트 프로토콜)를 가져올 수 있다. 화면 `Dependency`가 포트를 요구하는 동안만이고, 4단계에서 화면이 UseCase만 받게 되면 막는다. 업무 영역 Infrastructure(`AuthInfrastructure`, `ItemInfrastructure`)는 지금도 막는다.
6. Infrastructure는 `RIBsChannel`을 가져올 수 있다. 포트 계약(`ShellProvided`, `ShellCallError`)에만 쓴다. Infrastructure의 허용 목록은 자기 영역의 Data·Domain, 기술 Infrastructure, `RIBsChannel`, Foundation으로 닫는다. 검사기는 목록에 없는 모듈(`RIBs`, SwiftUI, UIKit 등)을 모두 막는다.
7. 포트의 자리는 시그니처로 정한다. 업무 영역의 Domain 값을 주고받으면 그 영역의 Infrastructure에, 업무를 모르면 기술 Infrastructure에 둔다. 그래서 `AuthService`는 `AuthInfrastructure`, `ShareFailureInbox`는 `ItemInfrastructure`다. `HistoryStore`는 코어가 만든 문자열을 해석하지 않고 읽고 쓰기만 하므로 기술(`HistoryInfrastructure`)이다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 표를 그대로 두고 전부 예외 목록에 넣기 | 1~3과 6은 5단계까지 끝나도 없어지지 않는다. 예외 목록은 비우는 것이 목표다 |
| 화면 계약의 `ViewJSON`을 각 `Interface`에 복사하기 | 같은 규칙이 화면마다 한 벌씩 생긴다 |
| Data가 모든 Domain을 가져오게 하기 | 영역 사이 의존이 Data에서 몰래 늘어난다 |
| `CommandFailure`를 `ItemDomain`에 두기 | `Connection`과 `Account`가 이 값 하나 때문에 `ItemDomain`에 의존한다 |
| `startTask`를 화면마다 만들기 | 활성 구간 밖 호출을 잡는 규칙이 화면마다 달라질 수 있다 |
| Infrastructure에서 화면·조립 모듈만 막고 나머지는 허용하기 | `RIBs`나 SwiftUI를 가져와도 검사가 지나친다 |
| `AuthService`·`ShareFailureInbox`를 기술 Infrastructure에 두고 Domain import를 허용하기 | 기술 모듈이 업무 값을 알게 되고, 그 모듈을 쓰는 다른 영역까지 `AuthDomain`·`ItemDomain`에 묶인다 |
| 두 포트를 그 영역 Domain에 의존 프로토콜로 선언하기 | Domain이 `RIBsChannel`을 가져와야 한다. Domain은 `<영역>Domain`만 가져온다 |

#### 결과

- 얻는 것: 표가 실제 의존과 맞아 예외 목록에는 4·5단계에 할 일만 남는다.
- 비용: `CommonDomain`이 다시 잡동사니 모듈이 될 수 있다. 새 값을 넣기 전에 한 영역의 것인지 먼저 본다. 이 규칙은 리뷰에서 본다. Infrastructure가 새 프레임워크를 써야 하면 허용 목록을 먼저 고쳐야 한다. `RIBsChannel`을 포트 계약에만 쓰는지는 검사기가 보지 않으므로 리뷰에서 본다.

#### 관련

ADR-0024, ADR-0026, ADR-0029(결정 2·4·7·8·10), [구조 규칙](../architecture.md) 0절, [이전 계획](../planning/clean-architecture-migration-plan.md) 3단계
