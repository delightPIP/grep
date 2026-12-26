### ADR-0036 서버 요청은 영역별 `RemoteDataSource`로 나누고, 토큰·JSON·오류 분류는 `RemoteAPI` 하나가 맡는다
- 상태: 제안
- 날짜: 2026-12-26
- 영역: 공통

> **요약** DataSource 프로토콜과 DTO는 `<영역>Data`에, 구현은 `<영역>Infrastructure`에 둔다. 구현은 경로와 DTO만 정하고 나머지는 `NetworkInfrastructure`의 `RemoteAPI`에 맡긴다. 여러 영역이 함께 쓰는 DTO와 원격 오류는 새 모듈 `CommonData`에 둔다. 공용 `GrepData`는 없앤다. Domain은 `Codable`과 Foundation을 쓰지 않는다.

#### 배경

ADR-0029 결정 6은 DataSource 프로토콜과 DTO를 Data에, 구현을 Infrastructure에 두고 Domain에서 Foundation을 빼게 했다. 5단계에서 이것을 옮기려면 ADR-0029가 정하지 않은 것을 정해야 했다.

- 서버 API와 그 보조 코드 16개 파일이 영역 없는 `GrepData` 한 모듈에 있었다. 토큰 붙이기, JSON 변환, 오류 분류를 파일마다 `ItemsAPI`의 함수로 나눠 썼고, `<영역>Data`가 `NetworkInfrastructure`를 가져왔다.
- 자료 요약(`ItemSummary`)의 응답 모양은 Item, Bundle, Search가 함께 쓴다. `<영역>Data`는 다른 영역의 Data를 가져올 수 없다.
- 서버 오류의 뜻은 영역마다 다르다. 묶음의 404는 `없는 묶음`이고 저장의 404는 서버 오류다. 상태 코드를 그대로 넘기면 Data가 HTTP를 안다.
- 연결 끊김 알림의 확인과 여러 건 저장은 처음 계정으로 끝까지 보내야 한다(ADR-0030, COM-006).
- Domain의 시점 낱말 해석(`지난주`, `11월`)이 Foundation의 `Calendar`를 썼다. 저장 키는 화면이 Foundation의 `UUID`로 만들었다.
- 화면 JSON(`ViewJSON`)과 터미널 기록이 글로 바꿀 때 Foundation의 `JSONEncoder`를 썼다.

#### 결정

1. `<영역>Data`는 `<이름>RemoteDataSource` 프로토콜을 선언한다. 메서드는 DTO를 돌려주고 `RemoteDataSourceError`를 던진다. 경로, 상태 코드, 토큰은 시그니처에 없다. DTO → Entity 변환과 오류 → 도메인 결과 변환은 Data에서만 한다.
2. `<영역>Infrastructure`의 `<이름>RemoteDataSourceImpl`은 `RemoteAPI`를 받아 경로와 DTO만 정한다.
3. `NetworkInfrastructure`의 `RemoteAPI`가 토큰 받기, 요청 만들기, JSON 변환, 응답 분류를 맡는다. `AccessTokenProvider`를 받는 곳은 여기뿐이다. ADR-0035의 결정 1·3·4를 다음으로 바꾼다. 요청마다 새로 받는 것(결정 2)과 공유 저장·이름 검사(결정 5·6)는 그대로다.
   - 결정 1: `AccessTokenProvider`를 생성자로 받는 곳은 Repository 구현이 아니라 `RemoteAPI`다.
   - 결정 3: 토큰이 없거나, 받지 못하거나, 기다리는 사이 취소됐을 때 요청하지 않는 판단은 `RemoteAPI`가 하고 `RemoteDataSourceError`(`sessionExpired`, `loginUnavailable`, `cancelled`)로 던진다. 만료·취소 결과로 바꾸는 것은 Repository 구현이다. `loginUnavailable`은 만료로 바꾸되, 모든 AI 도구 연결 끊기(`revokeAll`)만 다시 시도할 수 있게 실패로 바꾼다.
   - 결정 4: App은 로그인 세션 구현 하나를 Repository가 아니라 `RemoteAPI`에 넘긴다.
4. 여러 영역이 함께 쓰는 DTO(`ItemSummaryDTO`, `ErrorDTO` 등)와 `RemoteDataSourceError`는 `CommonData`에 둔다. 모든 `<영역>Data`와 Infrastructure가 가져올 수 있다. ADR-0034 결정 3(Data)과 결정 6(Infrastructure)의 허용 목록에 `CommonData`를 더하는 것이다. 한 영역만 쓰는 DTO는 두지 않는다.
5. 서버의 거절은 `RemoteDataSourceError.rejected(RemoteRejection, ErrorDTO)`로 넘긴다. `RemoteRejection`은 상태 코드 대신 갈래(`notFound`, `tooLarge` 등)만 담는다.
6. 여러 요청을 한 계정으로 보내야 하는 DataSource는 `pinnedToCurrentAccount()`를 둔다. 토큰을 한 번 받아 그 토큰만 쓰는 DataSource를 돌려준다.
7. 한 영역의 Data가 다른 영역의 자료를 함께 쓰면 그 영역의 Repository 프로토콜을 받는다. 보관함은 묶음을 `BundleRepository`로, 설정은 연결을 `ConnectionRepository`로 읽는다. 구현은 App이 넣는다.
8. Domain은 `Codable`과 Foundation을 쓰지 않는다. 날짜는 `CommonDomain`의 `CalendarDay`·`ZonedInstant`로 계산한다. 결과 값만 두던 `CommonDomain`(ADR-0034 결정 4)에 날짜 값도 두고, 이 값을 만드는 Infrastructure(`DeviceCalendarImpl`)가 `CommonDomain`을 가져올 수 있게 한다(ADR-0034 결정 6의 허용 목록에 더한다). 시각의 초는 `Int64`로 센다(웹 wasm32의 `Int`는 32비트라 2038년을 넘기면 넘친다). 기기의 오늘과 시간대는 `SearchDomain`의 의존 프로토콜 `DeviceCalendar`로 받는다. 저장 키는 `ItemDomain`의 `SaveKeySource`로 받는다. 서버 값과 이름이 같은 enum의 원시 문자열은 화면 계약이 쓰므로 남긴다.
9. `PresentationCommon`은 `RIBsChannel`을 가져올 수 있다. `ViewJSON`을 글로 쓰고 읽는 `JSONValue`에만 쓴다.
10. 플랫폼 포트와 원격 구현이 한 모듈에 있으면(`Network`, `Item`) 포트 파일을 `Sources/Port`에 둔다. bridge-gen은 입력 폴더의 모든 import를 생성 코덱에 옮기므로, 나누지 않으면 플랫폼 코드가 `<영역>Data`를 가져오게 된다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| DataSource 구현마다 전송과 토큰을 직접 다루기 | 토큰, 취소, 오류 분류가 12개 구현에 반복된다 |
| 토큰은 ADR-0035대로 Repository가 받아 DataSource에 넘기기 | DataSource 메서드마다 토큰 인자가 생기고, Data가 `NetworkInfrastructure`의 프로토콜을 알아야 한다 |
| `ItemSummaryDTO`를 영역마다 두기 | 같은 응답 모양을 세 번 적고, 칸이 바뀌면 세 곳을 고친다 |
| `ItemSummaryDTO`를 `ItemData`에 두고 다른 Data가 가져오게 하기 | Data끼리 의존하게 된다(ADR-0029 결정 10이 막는다) |
| 보관함이 묶음 DataSource를 직접 받기 | `SearchData`가 `BundleData`를 가져와야 한다. 묶음의 오류 변환도 두 벌이 된다 |
| DataSource가 상태 코드를 그대로 넘기기 | HTTP를 모르는 Data 테스트를 쓸 수 없고, 숫자의 뜻을 영역마다 다시 적는다 |
| Domain이 `FoundationEssentials`만 쓰게 허용하기 | Domain이 기기 시간대와 지금 시각을 직접 읽는다(`TimeZone.current`, `Date()`). 플랫폼이 넣는 `DeviceTime`을 지나지 않아, 웹에서는 보관함이 쓰는 브라우저 시간대(`BrowserTime`)와 다르게 계산할 수 있다 |
| JSON 쓰기·읽기를 `PresentationCommon`에 직접 만들기 | 이미 의존하는 라이브러리에 같은 일을 하는 `JSONValue`가 있다 |

#### 결과

- 얻는 것: Data 테스트가 HTTP 없이 DTO로 변환과 오류만 본다. import 예외 목록이 비었다. 서버 계약의 칸이 바뀌면 DTO만 고친다.
- 비용: 요청 하나를 더할 때 DTO, 프로토콜, 구현, Fake를 함께 고친다. `CommonData`가 잡동사니가 될 수 있어, 두 영역 이상이 쓰는지 리뷰에서 본다. `ViewJSON`이 쓴 글은 `/`를 `\/`로 바꾸지 않는다. 읽기는 둘 다 된다.

#### 관련

ADR-0024, ADR-0026, ADR-0029(결정 4·6·10), ADR-0030, ADR-0034(결정 2·3·4·6), ADR-0035(결정 1·3·4), ACC-001, COM-006, COM-010, [구조 규칙](../architecture.md) 1절, [이전 계획](../planning/clean-architecture-migration-plan.md) 5단계
