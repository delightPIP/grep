### ADR-0035 접근 토큰은 Repository 구현이 `AccessTokenProvider`로 받고, UseCase와 화면은 토큰을 모른다
- 상태: 제안 (일부 대체됨: 결정 1·3·4 → ADR-0036)
- 날짜: 2026-12-26
- 영역: 공통

> **요약** `NetworkInfrastructure`에 토큰을 주는 프로토콜 `AccessTokenProvider`를 두고, App이 로그인 세션을 여기에 연결해 Repository 구현에 넘긴다. 토큰이 없으면 Repository가 요청하지 않고 그 동작의 만료 결과를 돌려준다. 공유 저장은 토큰 하나에 묶인 `ShareSaveSession`으로 한다.

#### 배경

ADR-0029 결정 5·9는 화면이 UseCase와 Entity만 알고, 토큰 주입은 App에서 한다고 정했다. 토큰을 어느 계층이 어떻게 받는지는 정하지 않았다. 지금까지는 화면 코드 18개 파일이 `AuthService.accessToken()`을 부르고, 받은 토큰을 Repository 인자로 넘겼다. 토큰이 없을 때 만료로 넘어가는 처리와, 토큰을 기다리다 취소된 경우의 처리도 화면마다 있었다.

함께 지켜야 하는 동작이 셋 있다.

- 세션이 없으면 서버에 요청하지 않고 만료로 처리한다(ACC-001 규칙 7).
- 토큰을 받는 사이에 화면이 떨어졌으면 만료를 알리지 않는다.
- 공유 저장은 칸을 넣은 계정인지 확인한 뒤 같은 계정으로 저장한다(COM-006). 확인과 저장 사이에 토큰을 다시 받으면 그새 바뀐 계정으로 저장할 수 있다.

#### 결정

1. `AccessTokenProvider`는 `NetworkInfrastructure`에 둔다. Repository 구현이 생성자로 받는다. Domain의 Repository 프로토콜과 UseCase에는 토큰 인자가 없다.
2. 토큰은 요청마다 새로 받는다. 한 동작이 한 묶음으로 보내는 여러 건 저장은 묶음 전체에 토큰 하나를 쓴다.
3. 토큰이 없거나 받지 못하면 Repository가 요청하지 않고 만료 결과를 돌려준다. 기다리는 사이 취소됐으면 취소 결과를 돌려준다. 화면은 서버가 401로 답한 경우와 같은 분기로 처리한다.
4. App은 로그인 세션 구현(`AuthSessionImpl`) 하나를 모든 Repository에 넘긴다.
5. 앱 트리 없이 저장하는 진입점(iOS 공유 확장·대기열, Android 공유 세션)은 `ShareSaveSession`을 쓴다. 토큰을 한 번 받아 계정(`subject`)과 저장 UseCase를 묶은 값이다.
6. `Scripts/check-architecture.sh`가 `core/Features`와 `core/Core/Domain`에서 `accessToken`이라는 이름을 막는다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 토큰을 붙이는 `HTTPTransport` 장식자를 App이 만들기 | 전송은 응답 아니면 통신 오류만 돌려준다. 세션 없음과 취소를 통신 오류에 섞어 넣어야 하고, `ObservedTransport`가 이것을 연결 끊김(COM-010)으로 셀 수 있다. 토큰 없이 부르는 요청(`/health`)도 따로 갈라야 한다 |
| UseCase가 토큰을 받아 Repository에 넘기기 | Domain이 인증 방식을 알게 되고, 토큰 처리가 UseCase마다 반복된다 |
| 로그인할 때 받은 토큰으로 Repository를 만들기 | 토큰은 중간에 새로 발급된다. 만료된 토큰을 계속 쓰게 된다 |
| 공유 저장도 요청마다 토큰을 받기 | 계정을 확인한 뒤 다른 계정으로 저장할 수 있다(COM-006 위반) |

#### 결과

- 얻는 것: 화면과 UseCase에서 토큰 처리가 없어진다. 만료 처리가 결과 분기 하나로 모인다. 화면 테스트는 토큰을 준비하지 않는다.
- 비용: Data가 `NetworkInfrastructure`를 가져온다. 이미 예외 목록에 있는 의존이고, 5단계에서 DataSource 구현이 Infrastructure로 내려갈 때 `AccessTokenProvider`를 받는 곳도 함께 옮긴다. 요청을 여러 번 보내는 명령은 토큰도 그만큼 받는다. 클라이언트 로그인 모듈이 유효한 토큰을 들고 있어 서버 요청이 늘지는 않는다.

#### 관련

ADR-0029(결정 5·9), ADR-0034(결정 5), ACC-001, COM-006, COM-010, [이전 계획](../planning/clean-architecture-migration-plan.md) 4단계
