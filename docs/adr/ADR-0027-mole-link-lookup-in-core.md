### ADR-0027 이미 저장한 링크 확인은 core 두더지 세션이 끝내고, 플랫폼에는 카드와 남은 할 일만 준다
- 상태: 대체됨 (→ ADR-0032)
- 날짜: 2026-12-04
- 영역: 공통

> **요약** core Desktop 피처에 두더지 세션(`MoleSession`)과 링크 확인 계약(`MoleLinkRepository`)을 두고, 구현(`MoleLinkRepositoryImpl`)은 새 `DesktopData`가 `GET /items/lookup`으로 한다. 세션은 `MoleLogic`이 내는 `lookUpLink`를 플랫폼에 넘기지 않고 직접 확인한 뒤, 바뀐 카드를 `onOutput`으로 낸다. 웹 빠른 창은 그 결과를 `moleConnect`로 받아 두더지 창에 보내고, 맥은 `MoleController`가 같은 세션을 쓴다.

#### 배경

ADR-0020으로 두더지 판단은 core로 모았지만, 이미 저장한 링크 확인(COM-003 규칙 5)은 판단이 시키는 일(`lookUpLink`)로 남아 플랫폼마다 따로였다. 웹은 두더지 창이 `link-lookup.ts`로 서버를 직접 불렀고, 맥은 늘 `unknown`을 돌려줘 이미 저장한 링크도 매번 물었다(#336 1부).

#### 결정

1. GrepData `ItemsAPI.lookupLink`가 `GET /items/lookup`을 부른다. 200은 있음, 404는 없음(휴지통 포함), 나머지는 확인 못 함이다.
2. core `DesktopDomain`에 `MoleLinkRepository`와 `MoleSession`을 둔다. 세션은 상태를 쥐고 `MoleLogic`에 소식을 넘기며, `lookUpLink`는 직접 처리한다. 확인 뒤 카드나 할 일이 바뀔 때만 `onOutput`을 부른다.
3. 새 `DesktopData`의 `MoleLinkRepositoryImpl`이 앱 포트(`HTTPTransport`, `AuthService`)로 계약을 구현한다. 로그인 전이면 묻지 않고 `unknown`이다.
4. 웹은 빠른 창 core가 앱 포트로 세션을 만든다(`WebMole`). 나중에 끝난 결과는 `@JS` 프로토콜 `MoleOutputBridge`(`moleConnect`)로 JS에 보내고, `MoleBrainHost.deliver`가 두더지 창에 전한다.
5. 맥 `MoleController`는 `MoleLogic` 대신 세션을 쥐고, `MoleEffectHandler`에서 `lookUpLink`를 뺀다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 링크 확인을 플랫폼 포트로 둔다(웹 TS·맥 Swift가 구현) | 같은 HTTP 호출을 플랫폼마다 다시 짠다. 플랫폼이 HTTP 요청을 만들지 않는다는 규칙(architecture.md 3절)과 맞지 않는다 |
| `MoleLogic`을 async로 바꿔 안에서 확인한다 | 순수 함수로 둔 판단 테스트가 모두 비동기로 바뀐다. 시간·통신을 모르는 판단과 통신을 섞는다 |
| 웹 `moleHandle`을 비동기로 바꿔 확인이 끝난 뒤 답한다 | 확인하는 동안 다른 소식(마우스 올림 등)의 답이 늦어진다 |

#### 결과

- 얻는 것: 맥에서도 규칙 5가 동작한다. 웹 두더지 창이 서버·로그인 모듈을 부르지 않는다(`link-lookup.ts` 삭제).
- 비용: 웹에 BridgeJS 내보내기(`moleConnect`)가 하나 늘었다. 두더지 통로는 여전히 앱 채널 밖의 손 통로다.

#### 관련

ADR-0020, COM-003 규칙 5, #336
