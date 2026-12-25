# core 클린 아키텍처 이전 계획

[ADR-0029](../adr/ADR-0029-core-microfeature-clean-architecture.md)의 목표 구조로 옮기는 순서다. 목표 구조와 import 규칙은 [구조 규칙](../architecture.md)에 있다.

## 원칙

- 단계마다 PR 하나, 대략 400줄 안쪽. 큰 단계는 영역별 PR로 나눈다.
- 단계마다 core 패키지 테스트와 iOS·맥·Android·웹 빌드가 통과해야 머지한다.
- 동작은 바꾸지 않는다. 화면 계약(`Interface`)이 바뀌면 `bash Scripts/bridge-gen.sh`를 같은 PR에서 돌린다.
- 한 영역을 끝까지(Repository → 재배치 → UseCase → DataSource) 옮긴 뒤 다음 영역으로 가도 된다. 단계 순서만 지킨다.
- 옮기면서 없어진 import 위반은 같은 PR에서 `Scripts/check-architecture.sh`의 `IMPORT_BASELINE`에서도 지운다. 이 목록이 3~5단계에 남은 일이다.

## 업무 영역 (초안)

2단계 첫 PR에서 확정한다.

| 영역 | 지금 API |
|---|---|
| `Account` | `MeAPI`, `SettingsAPI.account` |
| `Item` | `ItemsAPI`, `ItemDetailAPI`, `ReviseAPI`, `SamplesAPI`, `ImportAPI`, `TrashAPI`, Desktop `MoleLinkRepositoryImpl`(`/items/lookup`) |
| `Search` | `BrowseAPI`, `SavedSearchAPI`, `ArchiveAPI`·`ArchiveQuery` |
| `Bundle` | `BundleAPI` |
| `Connection` | `ConnectionsAPI`, `ConnectionNoticesAPI` |
| `Handoff` | `HandoffAPI`, `EventsAPI` |

기술 Infrastructure: `Network`(`HTTPTransport`, `ObservedTransport`, JSON 변환), `Clipboard`, `File`, `Time`(`Sleeper`, `DeviceTime`), `History`(`HistoryStore`), `Auth`(`AuthService`).

## 단계

| 단계 | 하는 일 | 끝난 기준 |
|---|---|---|
| 1. 결정 | ADR-0029, 구조 규칙, 이 계획 | 머지 |
| 2. Repository | `TerminalInteractor`·`LoggedInInteractor`·명령 모듈의 `…API` 직접 호출을 영역 Repository 프로토콜 뒤로 옮긴다. 구현은 App이 넣는다 | Features에서 `GrepData` import 0 |
| 3. 재배치 | `GrepDomain`·피처 `Shared/Domain` → `Core/Domain/<영역>`, Repository 구현 → `Core/Data/<영역>`, 포트 → `Core/Infrastructure/<기술>`, 대역 → `Core/Testing/<영역>`. `ViewJSON` → `PresentationCommon`. 플랫폼 매니페스트 갱신 | `Features/*/Shared` 없음 |
| 4. UseCase | 화면 동작마다 UseCase 프로토콜·Impl을 Domain에 두고, Interactor·명령 모듈은 UseCase만 받는다 | Features에서 Repository 프로토콜 참조 0 |
| 5. DataSource·DTO | `…API`를 DataSource 프로토콜·DTO(Data)와 DataSource 구현(Infrastructure)으로 나눈다. Entity의 `Codable`·Foundation 제거 | Domain에 `Codable`·Foundation 0 |
| 6. 기계 검사 | import 허용 표 검사는 3단계 도중에 앞당겨 넣었다. 남은 일은 옛 배치용 예외(`GrepDomain` 허용, `Shared/Domain` 경로)를 스크립트에서 빼는 것이다 | `IMPORT_BASELINE` 비움, CI 통과 |

## 진행

- 도달 신호(COM-010): 조립이 `ObservedTransport` 하나를 Repository에 넘기고, 터미널이 `ReachabilitySource`로 받는다. 측정 이벤트는 표시에 넣지 않으려고 원래 전송으로 보낸다(`HandoffRepositoryImpl`의 `eventTransport`).
- 2단계 정리: 앱 코드는 `GrepData`를 import하지 않는다. 보관함·설정·데스크톱 피처의 `Shared/Data`(`ArchiveAPI`·`SettingsAPI`·`MoleLinkRepositoryImpl`)는 화면이 이미 Repository 뒤에 있어 3단계 재배치에서 영역 Data로 옮긴다.

| 단계 | 영역 | PR | 상태 |
|---|---|---|---|
| 1 | — | #380 | 끝 |
| 2 | Account·Connection(LoggedIn의 `/me`·연결 알림) | #381 | 끝 |
| 2 | Connection(터미널 `연결`·`연결 끊기`). 도달 신호를 터미널이 직접 받음 | #382 | 끝 |
| 2 | Item: 휴지통(`TrashRepository`) | #383 | 끝 |
| 2 | Bundle(`BundleRepository`) | #384 | 끝 |
| 2 | Search(`SearchRepository`·`SavedSearchRepository`), `/health`를 `ReachabilitySource.checkReachability`로 | #385 | 끝 |
| 2 | Item: 열기·고치기(`ItemRepository`) | #386 | 끝 |
| 2 | Item: 가져오기·샘플(`ImportRepository`·`SampleRepository`) | #389 | 끝 |
| 2 | Item: 저장(`SaveRepository`). 저장 타입을 `GrepDomain`으로, 플랫폼 어댑터는 별칭으로 그대로 | #390 | 끝 |
| 2 | Handoff(`HandoffRepository`). `TerminalData` 삭제, 터미널 자체 전송 삭제 | #391 | 끝 |
| 2 | 플랫폼: iOS·맥 휴지통(`HTTPTrashClient`), 맥 두더지 놓기(`MacDropSaver`) | #392 | 끝 |
| 2 | 플랫폼: iOS·Android 공유 저장(`CoreShareSaver`·`ShareSaver`). `SaveRepository.createUpload` 추가 | #393 | 끝 |
| 3 | Search: 보관함 `Shared`(`ArchiveDomain`·`ArchiveData`·`ArchiveSharedTesting`)를 `SearchDomain`·`SearchData`·`SearchTesting`으로 | #394 | 끝 |
| 3 | Account: 설정 `Shared`(`SettingsDomain`·`SettingsData`·`SettingsSharedTesting`)를 `AccountDomain`·`AccountData`·`AccountTesting`(새 모듈)으로 | #395 | 끝 |
| 3 | Desktop: 링크 확인(`MoleLinkRepository`·구현)을 Item 영역으로, 두더지 판단(`DesktopDomain`)을 `Features/Desktop/Sources`(`FeatureDesktop`)로. `DesktopData` 삭제 | — | 진행 중 |
| 6 | import 허용 표 검사와 `IMPORT_BASELINE`(파일 100개, 162건), 플랫폼 조립·테스트 대역 검사. 선언 없이 쓰던 core 모듈 의존을 매니페스트에 적음 | — | 진행 중 |
| — | 플랫폼 6곳의 Repository 조립을 `GrepAppRoot`로, Android 테스트 대역을 `GrepBridgeDemo`로(ADR-AND-033) | — | 진행 중 |
