# 2026-12-26 · 서버 API를 DataSource·DTO로 나누고 Domain에서 Foundation 빼기(ADR-0029 5단계)

- 작성자: kiseok
- 이슈·PR: 없음(ADR-0029 이전 계획 5·6단계)
- 커밋: 이 파일을 더한 커밋과 바로 앞 커밋

> **요약** 공용 `GrepData`를 영역별 `RemoteDataSource` 프로토콜 12개와 DTO(Data), 구현(Infrastructure)으로 나눠 없앴다. Domain·Data·화면에서 Foundation을, Domain에서 `Codable`을 뺐고 `IMPORT_BASELINE`은 68건에서 0건이 됐다. 범위는 사람이 정했다. 토큰·JSON·오류 분류를 `RemoteAPI` 하나에 모으는 방식(ADR-0036)은 AI가 제안한 상태다.

## 사용 도구

Claude Code(Opus 5.6), `swift test`, `tuist`·`xcodebuild`, bridge-gen, Orca(코디네이터가 맡긴 작업). 구현하던 세션이 API 오류로 끊겨, 새 세션이 스테이징된 변경을 이어받아 마무리했다.

## 요청

ADR-0029 5단계를 구현하고 6단계의 예외 목록을 비운다. 이어받은 세션은 iOS 테스트·빌드 실패를 고치고, 전체 검사를 다시 돌리고, ADR·이전 계획·이 기록을 마무리한 뒤 로컬 커밋까지 한다. 푸시와 PR은 하지 않는다.

## AI 산출물

- Data: 영역마다 `<이름>RemoteDataSource` 프로토콜과 DTO. DTO → Entity 변환과 오류 → 결과 변환은 여기서만 한다. 여러 영역이 함께 쓰는 DTO와 `RemoteDataSourceError`는 새 모듈 `CommonData`에 뒀다
- Infrastructure: `<이름>RemoteDataSourceImpl` 12개. 토큰 받기, 요청 만들기, JSON 변환, 응답 분류는 `NetworkInfrastructure`의 `RemoteAPI`가 맡는다. 여러 요청을 한 계정으로 보내는 곳은 `pinnedToCurrentAccount()`를 쓴다
- Domain: 날짜 셈을 `CalendarDay`·`ZonedInstant`로 직접 하고, 기기의 오늘과 시간대는 `DeviceCalendar`, 저장 키는 `SaveKeySource`로 받는다. UseCase 2개(`ParsePeriodUseCase`, `IssueSaveKeyUseCase`)를 더했다
- 화면: `ViewJSON`과 터미널 기록이 `JSONEncoder` 대신 `RIBsChannel`의 `JSONValue`로 글을 쓰고 읽는다
- `Scripts/check-architecture.sh`: `IMPORT_BASELINE`을 비우고 `GrepData` 허용을 뺐다. Domain의 `Codable` 검사를 더했다
- `Scripts/bridge-gen.sh`: 원격 구현이 있는 모듈은 포트 폴더(`Sources/Port`)만 읽게 했다. 생성된 코덱과 TS·Kotlin 타입은 바뀌지 않았다
- 문서: ADR-0036(제안), 구조 규칙, 이전 계획(5·6단계 끝)

## 사람의 판단

- 작업 범위(DataSource·DTO 분리, `GrepData` 제거, Domain의 Foundation 제거)와 푸시하지 않는 것은 사용자가 정했다
- 아래는 AI가 정했고 사람이 아직 확인하지 않았다
  - ADR-0036의 결정 10개. 이 가운데 결정 3은 ADR-0035 결정 1(토큰은 Repository 구현이 받는다)을 바꾼다
  - 구조 검사의 허용 표에 `CommonData`(모든 Data·Infrastructure)와 `RIBsChannel`(`PresentationCommon`)을 더한 것

## 동작이 달라진 곳

화면 계약과 서버 요청의 모양은 바꾸지 않았다. 다음은 달라졌다.

1. 터미널의 시점 낱말(`지난주`, `11월`)을 `TimeZone.current`가 아니라 플랫폼이 넣는 `DeviceTime`으로 계산한다. 웹에서는 보관함과 같은 브라우저 시간대(`BrowserTime`)를 쓴다
2. `ViewJSON`이 쓴 글은 `/`를 `\/`로 바꾸지 않는다. 전에 남긴 기록은 그대로 읽는다
3. `모든 기기에서 로그아웃`이 토큰을 받는 사이 취소되면 요청하지 않고 취소로 끝난다. 전에는 받은 토큰으로 요청을 보냈다

## 검증

- core 패키지 9개 `swift test` 716건이 통과했다(4단계 뒤 653건). `Core` 228, `Common` 12, `Desktop` 45, `Terminal` 332, `Archive` 27, `Settings` 10, `LoggedOut` 9, `LoggedIn` 23, `App` 30
- 테스트 이름과 `#expect` 줄을 전후로 대조했다. 없어진 테스트 4건은 모두 `AccessTokenProvider.withToken`의 것이고 같은 확인이 `RemoteAPITests`에 있다. 바뀐 기대값 3줄은 `ArchiveQuery`의 조건 타입이 문자열에서 enum으로 바뀐 것이며, 요청 글자는 `Infrastructure/Search/Tests`에서 본다
- `android/swift` 호스트 테스트 18건, iOS 전체 테스트 359건, 맥 `GrepMacPlatform` 65건·`FeatureMacMole` 20건이 통과했다
- iOS 앱과 맥 앱이 Debug로 빌드됐다
- 웹의 `GrepWebSupport`와 화면 타깃 4개를 호스트에서 빌드했다. `GrepWeb`은 의존하는 JavaScriptKit이 호스트에서 빌드되지 않아 확인하지 못했다. 소스가 이번에 바뀐 API를 쓰지 않는 것만 검색으로 봤다
- `bridge-gen.sh --check`, `check-architecture.sh`(예외 0건), `check-docs.sh`, `check-policy-acceptance.sh`가 통과했다

## 검증하지 못한 것

1. 웹 Wasm 빌드: 이 맥에 Wasm Swift SDK가 없다. CI의 웹 잡에서 확인한다
2. Android `.so` 교차 빌드와 Gradle: Android SDK·NDK가 없다. CI의 Android 잡에서 확인한다
3. Linux의 core 테스트: CI의 core 잡에서 확인한다. Foundation 대신 직접 만든 날짜 셈은 맥에서만 돌렸다
4. 앱을 띄워 화면을 보지는 않았다
5. 서버는 주석 한 줄만 고쳐 테스트하지 않았다
6. 끊긴 세션이 테스트를 먼저 실패시키고 구현했는지는 남은 기록으로 확인할 수 없다

## AI의 오류와 정정

1. `ItemSummary`에서 `Codable`을 뺀 뒤 iOS 휴지통의 `TrashListEntry`에 `Decodable`이 남아 iOS 테스트와 앱이 빌드되지 않았다. 이 타입은 JSON에서 만들지 않으므로 `Decodable`을 뺐다
2. `ZonedInstant`가 초를 `Int`로 셌다. 웹(wasm32)의 `Int`는 32비트라 기기 시계가 2038-01-19를 넘으면 앱이 멈춘다. 이전 코드는 `Date`를 써서 이 문제가 없었다. 이어받은 세션이 코드를 읽다 찾아 `Int64`로 바꾸고 경계 값 테스트를 더했다. 이 테스트는 64비트 호스트에서는 고치기 전에도 통과한다
3. 없어진 `ItemsAPI`를 가리키는 주석이 iOS와 서버에 남아 있어 새 이름으로 고쳤다

## 발견 사항

1. bridge-gen은 입력 폴더의 모든 import를 생성 코덱에 옮긴다. 포트와 원격 구현이 한 폴더에 있으면 플랫폼 코드가 `<영역>Data`를 가져오게 된다
2. core의 정수 크기 문제는 맥·iOS 테스트로 드러나지 않는다. 웹 잡은 빌드와 웹 테스트만 하고 core 테스트를 wasm에서 돌리지 않는다

## 근거 링크

- 설계: [ADR-0029](../../adr/ADR-0029-core-microfeature-clean-architecture.md) 결정 6·10, [ADR-0035](../../adr/ADR-0035-access-token-provider-in-repositories.md) 결정 1, [ADR-0036](../../adr/ADR-0036-remote-data-source-dto.md)
- 계획: [이전 계획](../../planning/clean-architecture-migration-plan.md) 5·6단계
