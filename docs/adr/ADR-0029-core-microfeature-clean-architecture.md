### ADR-0029 공유 코어를 µFeature × 클린 아키텍처로 나눈다: 화면은 Features, 나머지는 Core 계층·업무 영역 모듈
- 상태: 채택
- 날짜: 2026-12-07
- 영역: 공통

> **요약** `core/Features`에는 화면(Presentation)만 두고, Domain·Data·Infrastructure는 `core/Core` 아래에서 계층 먼저, 그 안에서 업무 영역 단위(`<영역>Domain`·`<영역>Data`·`<영역>Infrastructure`)로 나눈다. 화면은 동작마다 하나인 UseCase로만 업무를 부르고, 구현체는 `App`에서만 만든다. ADR-0018을 대체한다.

#### 배경

ADR-0018은 피처마다 `Shared/{Domain,Data}`를 두었다. 업무 영역이 화면에 묶이고, 여러 화면이 쓰는 API는 `GrepData`에 모였다. 그 결과:

- 터미널 명령 모듈 다섯, `TerminalInteractor`, `LoggedInInteractor`가 `…API`를 직접 부른다(구조 규칙 3절 2의 예외).
- Repository가 있는 영역은 Archive·Settings·Desktop(MoleLink)뿐이다.
- `…API`가 요청 생성·JSON 해석·결과 변환을 한 곳에서 한다. Data와 Infrastructure가 섞여 있다.
- Domain 값이 `Codable`이라 서버 형식을 알고, Domain이 Foundation을 가져온다.

개발자는 `apple-dev:microfeature-clean-architecture` 기준으로 모두 맞추기로 했다.

#### 결정

1. `core/Features/<화면>`은 Presentation만 둔다: `Interface`, `Sources`, `Testing`, `Tests`. Example은 플랫폼 쪽 화면 폴더에 둔다.
2. 화면 계약(`<화면>ViewState`·`<화면>ViewAction`·`<화면>Slot`)은 bridge-gen 규칙(ADR-0023, ADR-0028)대로 `Interface`에 둔다. 웹·Android 코덱 생성 때문에 스킬의 "ViewState는 Sources" 규칙의 예외다.
3. 터미널 명령 모듈(`TerminalSave` 등)은 터미널 µFeature의 Presentation 하위 모듈로 남긴다. API 대신 UseCase를 부른다.
4. `core/Core`는 `Domain/<영역>`, `Data/<영역>`, `Infrastructure/<영역 또는 기술>`, `Testing/<영역>`으로 나눈다. 모듈 이름은 `<영역><계층>`이다(`ItemDomain`, `NetworkInfrastructure`).
5. 화면 동작마다 UseCase 하나를 둔다. 그대로 넘기기만 하는 동작도 만든다. UseCase 프로토콜과 `<이름>UseCaseImpl`은 Domain에 둔다. Interactor와 명령 모듈은 UseCase와 Entity만 안다.
6. Data는 `RepositoryImpl`, DataSource 프로토콜, DTO, DTO→Entity 변환을 맡는다. Infrastructure는 DataSource를 구현한다. Domain Entity에서 `Codable`과 Foundation을 뺀다.
7. 플랫폼 포트(`ShellProvided`, ADR-0024)는 기술 Infrastructure로 옮긴다. 영역이 필요로 하는 시계·지연 같은 기능은 그 영역 Domain에 의존 프로토콜로 선언한다.
8. 두 화면 이상이 쓰는 표시 코드(`ViewJSON`, 행 표시 문구)는 `PresentationCommon`에 둔다.
9. 구현체 생성과 영역 사이 연결(토큰 주입 등)은 `App`에서만 한다.
10. import 허용 표는 `Scripts/check-architecture.sh`가 CI에서 검사한다.
11. 단계마다 PR 하나로 옮기고, 단계마다 4개 플랫폼 빌드를 통과시킨다. 순서는 [이전 계획](../planning/clean-architecture-migration-plan.md)에 둔다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| ADR-0018 구조를 두고 API 직접 호출만 Repository로 옮기기 | 업무 영역이 화면에 묶인 것과 `GrepData` 집중, Data·Infrastructure 혼재가 남는다 |
| 업무 규칙이 있는 동작만 UseCase로 만들기 | 화면이 Repository와 UseCase를 섞어 써 경계 검사가 복잡해진다. 규칙이 생기면 화면도 고쳐야 한다 |
| Domain 값의 `Codable`을 유지(DTO 없음) | 서버 형식 변경이 Domain과 화면까지 번진다. Domain에서 Foundation을 뺄 수 없다 |
| 브랜치 하나에서 한 번에 옮기기 | 리뷰 분량이 수천 줄이고, 중간 상태를 4개 플랫폼에서 검증할 수 없다 |
| 화면 계약을 스킬대로 Sources에 두기 | bridge-gen이 `Interface`의 계약으로 웹·Android 코덱을 만든다(ADR-0023) |

#### 결과

- 얻는 것: 화면이 Repository·API·DTO를 모른다. 업무 영역을 화면과 떼어 재사용·테스트한다. DataSource Fake로 Repository를 테스트한다. 모듈 이름으로 경계를 기계 검사한다.
- 비용: UseCase가 60개 안팎 생기고 상당수는 그대로 넘기기만 한다. DTO와 변환 코드가 는다. iOS·맥·Android·웹 매니페스트의 패키지·제품 목록이 바뀐다. 이전하는 동안 옛 배치와 새 배치가 섞여 있다.

#### 관련

ADR-0018(대체), ADR-0017, ADR-0023, ADR-0024, ADR-0028, [이전 계획](../planning/clean-architecture-migration-plan.md)
