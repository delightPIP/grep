# core 클린 아키텍처 이전 계획

[ADR-0029](../adr/ADR-0029-core-microfeature-clean-architecture.md)의 목표 구조로 옮긴 순서다. 여섯 단계가 모두 끝났다. 목표 구조와 import 규칙은 [구조 규칙](../architecture.md)에 있다.

## 원칙

- 단계마다 PR 하나, 대략 400줄 안쪽. 큰 단계는 영역별 PR로 나눈다.
- 단계마다 core 패키지 테스트와 iOS·맥·Android·웹 빌드가 통과해야 머지한다.
- 동작은 바꾸지 않는다. 화면 계약(`Interface`)이 바뀌면 `bash Scripts/bridge-gen.sh`를 같은 PR에서 돌린다.
- 한 영역을 끝까지(Repository → 재배치 → UseCase → DataSource) 옮긴 뒤 다음 영역으로 가도 된다. 단계 순서만 지킨다.
- 옮기면서 없어진 import 위반은 같은 PR에서 `Scripts/check-architecture.sh`의 `IMPORT_BASELINE`에서도 지운다. 5단계에서 목록이 비었다.

## 업무 영역

| 영역 | 옮기기 전 API | 옮긴 뒤 DataSource |
|---|---|---|
| `Account` | `MeAPI`, `SettingsAPI.account` | `AccountRemoteDataSource` |
| `Item` | `ItemsAPI`, `ItemDetailAPI`, `ReviseAPI`, `SamplesAPI`, `ImportAPI`, `TrashAPI`, Desktop `MoleLinkRepositoryImpl`(`/items/lookup`, ADR-0032로 없어짐) | `ItemRemoteDataSource`, `SaveRemoteDataSource`, `ImportRemoteDataSource`, `SampleRemoteDataSource`, `TrashRemoteDataSource` |
| `Search` | `BrowseAPI`, `SavedSearchAPI`, `ArchiveAPI`·`ArchiveQuery` | `SearchRemoteDataSource`, `SavedSearchRemoteDataSource`, `ArchiveRemoteDataSource` |
| `Bundle` | `BundleAPI` | `BundleRemoteDataSource` |
| `Connection` | `ConnectionsAPI`, `ConnectionNoticesAPI` | `ConnectionRemoteDataSource` |
| `Handoff` | `HandoffAPI`, `EventsAPI` | `HandoffRemoteDataSource` |
| `Auth` | 없음(로그인 수단·결과) | 없음 |
| `Terminal` | 없음(명령 해석, 터미널 기록·폴링 대기·연결 확인의 의존 프로토콜) | 없음 |

`CommonDomain`은 여러 영역이 함께 쓰는 결과 값(`CommandFailure`, `FetchOutcome`)과 날짜 값(`CalendarDay`, `ZonedInstant`)만 둔다([ADR-0034](../adr/ADR-0034-import-table-adjustments.md), 제안). `CommonData`는 여러 영역이 함께 쓰는 DTO와 원격 오류를 둔다([ADR-0036](../adr/ADR-0036-remote-data-source-dto.md), 제안).

기술 Infrastructure: `Network`(`HTTPTransport`, `ObservedTransport`, `RemoteAPI`), `Clipboard`, `File`, `Time`(`Sleeper`, `DeviceTime`), `History`(`HistoryStore`). 업무 영역에 딸린 포트는 영역 Infrastructure다: `Auth`(`AuthService`), `Item`(`ShareFailureInbox`). Domain 의존 프로토콜의 구현도 영역 Infrastructure에 있다: `Auth`(`AuthSessionImpl`), `Handoff`(`HandoffClipboardImpl`), `Item`(`DroppedFileStoreImpl`, `ShareFailureSourceImpl`, `SaveKeySourceImpl`), `Search`(`DeviceCalendarImpl`), `Terminal`(`TerminalHistoryStorageImpl`, `PollTimerImpl`, `ServerReachabilityImpl`).

## 단계

| 단계 | 하는 일 | 끝난 기준 |
|---|---|---|
| 1. 결정 | ADR-0029, 구조 규칙, 이 계획 | 머지 |
| 2. Repository | `TerminalInteractor`·`LoggedInInteractor`·명령 모듈의 `…API` 직접 호출을 영역 Repository 프로토콜 뒤로 옮긴다. 구현은 App이 넣는다 | Features에서 `GrepData` import 0 |
| 3. 재배치 | `GrepDomain`·피처 `Shared/Domain` → `Core/Domain/<영역>`, Repository 구현 → `Core/Data/<영역>`, 포트 → `Core/Infrastructure/<기술>`, 대역 → `Core/Testing/<영역>`. `ViewJSON` → `PresentationCommon`. 플랫폼 매니페스트 갱신 | `Features/*/Shared` 없음, `GrepDomain`·`GrepCore` 모듈 없음 |
| 4. UseCase | 화면 동작마다 UseCase 프로토콜·Impl을 Domain에 두고, Interactor·명령 모듈은 UseCase만 받는다 | Features에서 Repository 프로토콜 참조 0 |
| 5. DataSource·DTO | `…API`를 DataSource 프로토콜·DTO(Data)와 DataSource 구현(Infrastructure)으로 나눈다. Entity의 `Codable`·Foundation 제거 | Domain에 `Codable`·Foundation 0 |
| 6. 기계 검사 | import 허용 표 검사는 3단계 도중에 앞당겨 넣었다. 옛 배치용 예외(`GrepDomain` 허용, `Shared/Domain` 경로)는 3단계에서 뺐고 파일 자리 검사를 더했다. 4단계에서 화면 테스트의 기술 포트 허용(ADR-0034 결정 5)을 뺐고, 화면의 `…Repository`·`accessToken` 이름 검사를 더했다. 5단계에서 예외를 모두 비우고 `GrepData` 허용을 뺐으며, Domain의 `Codable` 검사를 더했다 | `IMPORT_BASELINE` 비움, CI 통과 |

## 진행

- 도달 신호(COM-010): 조립이 `ObservedTransport` 하나를 Repository에 넘기고, 터미널은 `ObserveReachabilityUseCase`·`CheckReachabilityUseCase`로 받는다. 측정 이벤트는 표시에 넣지 않으려고 원래 전송으로 보낸다(`HandoffRemoteDataSourceImpl`의 `eventAPI`). 보관함과 설정도 원래 전송을 쓴다(`PlatformServices.unobservedAPI`).
- 접근 토큰: `RemoteAPI`가 `AccessTokenProvider`로 받는다. 4단계에서는 Repository 구현이 받았고([ADR-0035](../adr/ADR-0035-access-token-provider-in-repositories.md), 제안), 5단계에서 Infrastructure로 내렸다([ADR-0036](../adr/ADR-0036-remote-data-source-dto.md), 제안).
- 화면이 받는 UseCase: 화면 `Dependency`에 하나씩 적는다. 터미널만 명령 모듈별 묶음 `TerminalUseCases`로 받는다(자리가 45개라 하나씩 적으면 부모 화면의 Dependency까지 길어진다).
- 예외(`IMPORT_BASELINE`): 남은 것이 없다.

  | 계층 | 4단계 전 파일·건수 | 4단계 후 파일·건수 | 5단계 후 |
  |---|---|---|---|
  | Domain | 5 · 5 | 5 · 5 | 0 |
  | Data | 31 · 58 | 31 · 56 | 0 |
  | 화면·표시 코드 | 18 · 39 | 7 · 7 | 0 |
  | 화면 테스트 | 11 · 48 | 0 · 0 | 0 |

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
| 3 | Desktop: 링크 확인(`MoleLinkRepository`·구현)을 Item 영역으로, 두더지 판단(`DesktopDomain`)을 `Features/Desktop/Sources`(`FeatureDesktop`)로. `DesktopData` 삭제 | #396 | 끝 |
| 6 | import 허용 표 검사와 `IMPORT_BASELINE`(파일 100개, 162건), 플랫폼 조립·테스트 대역 검사. 선언 없이 쓰던 core 모듈 의존을 매니페스트에 적음 | #503 | 끝 |
| — | 플랫폼 6곳의 Repository 조립을 `GrepAppRoot`로, Android 테스트 대역을 `GrepBridgeDemo`로(ADR-AND-033) | #503 | 끝 |
| 3 | Terminal: `Shared/Domain`을 `TerminalDomain`(core)으로, 줄 상태는 `FeatureTerminalInterface`로, `Shared/CommandKit`은 `TerminalCommandKit`으로 | #504 | 끝 |
| 3 | `GrepDomain` 분리: 값은 영역 Domain(`AuthDomain`·`CommonDomain` 새로 만듦), 표시 코드는 `PresentationCommon`, `DeviceTime`은 `TimeInfrastructure`. 재수출 삭제 | #504 | 끝 |
| 3 | `GrepCore` 분리: 포트 10개 파일을 영역·기술 Infrastructure로, `startTask`는 `PresentationCommon`으로 | #504 | 끝 |
| 3 | `GrepCoreTesting` 분리: 포트 대역을 `<기술>Testing`으로, 부모 Router 대역은 `PresentationCommonTesting`으로 | #504 | 끝 |
| 4 | 영역마다 UseCase 51개와 구현, 의존 프로토콜, `<영역>Testing` 대역. 접근 토큰을 Repository 구현이 받게 함 | #505 | 끝 |
| 4 | 화면(LoggedOut·LoggedIn·Archive·Settings·Terminal)과 명령 모듈을 UseCase로. 화면 테스트의 `<영역>Data`·포트·다른 화면 구현 import 삭제 | #505 | 끝 |
| 4 | 조립(`GrepAppRoot`)과 플랫폼: 휴지통·공유 저장·두더지 저장을 UseCase로 | #505 | 끝 |
| 5 | 영역마다 `…RemoteDataSource` 프로토콜 12개와 DTO(Data), 구현(Infrastructure). 공용 `CommonData`와 `RemoteAPI`. `GrepData` 삭제 | — | 끝(머지 전) |
| 5 | Entity의 `Codable`과 Domain·Data·화면의 Foundation 제거. 시점 낱말 해석은 `DeviceCalendar`, 저장 키는 `SaveKeySource`로 받음 | — | 끝(머지 전) |
| 6 | `IMPORT_BASELINE` 비움(68건 → 0건), Domain의 `Codable` 검사 | — | 끝(머지 전) |
