### ADR-0024 core 플랫폼 포트는 앱 채널 ShellProvided 규칙에 맞추고, 웹은 포트를 TS 셸로 구현한다
- 상태: 채택
- 날짜: 2026-12-04
- 영역: 공통

> **요약** core 플랫폼 포트 다섯 개(`AuthService`, `HTTPTransport`, `ClipboardPort`, `FilePort`, `HistoryStore`)를 carti-RIBs-Swift 0.3.0의 `ShellProvided` 규칙에 맞춘다. 메서드는 모두 `async throws(E)`이고 오류 열거형은 `ShellCallError`를 따른다. 웹은 포트를 BridgeJS JS 객체 대신 bridge-gen이 만든 `ChannelProxy`·`<Port>Shell`로 앱 채널 위에서 부른다. iOS·맥·Android는 같은 계약을 네이티브로 구현한다.

#### 배경

ADR-0023으로 웹 화면은 앱 채널로 옮겼지만 포트는 손으로 짠 JavaScriptKit 래퍼(`JSAuthService`, `JSClipboardPort`, `JSFilePort`, `JSHistoryStore`, `FetchHTTPTransport`)와 값 해석(`PortValues`)으로 남았다. 라이브러리 결정 0043은 셸이 제공하는 서비스를 `ShellProvided` 프로토콜로 밝히고 bridge-gen이 Swift 프록시와 TS 셸 인터페이스를 만들게 했다. bridge-gen은 메서드가 `async throws(E)`이고 E가 열거형일 때만 프록시를 만든다. 기존 포트에는 동기 메서드(`HistoryStore`, `FilePort.release`)와 오류 없는 메서드(`AuthService`, `ClipboardPort`)가 섞여 있었다(#364).

#### 결정

1. 다섯 포트는 `ShellProvided`를 따르고 메서드는 모두 `async throws(E)`다. E는 `ShellCallError`를 따르는 열거형이고 `cancelled`와 통로 실패(`transport`) 값을 가진다.
   - `HTTPTransportError`, `FileUploadError`: 통로 실패는 `unreachable`
   - `AuthServiceError`(새로 둠): `cancelled`, `unreachable`. 반환값(`SignInResult`, 토큰)은 그대로 둔다
   - `ClipboardError`(새로 둠): `cancelled`, `denied`. `ClipboardResult`를 지우고 실패는 던져서 알린다
   - `HistoryStoreError`(새로 둠): `cancelled`, `unavailable`. `load`·`save`·`clear`를 async로 바꾼다
2. core 호출 지점은 실패를 지금까지의 동작으로 바꾼다. 토큰·로그아웃은 `try?`로 없는 것처럼 다루고, 로그인 실패는 `.failed(reason: .disconnected)`로 본다.
3. 기록 저장(`save`·`clear`)은 앞선 쓰기가 끝난 뒤에 이어 쓰도록 한 줄로 세우고 RIB 수명에 묶지 않는다. 파일 정리는 `FilePort.releaseLater`로 결과를 기다리지 않는다.
4. 웹은 `AppChannel.platform(on:)`이 다섯 `ChannelProxy`를 만들어 core에 넘긴다. TS는 `ChannelShell`로 다섯 셸을 `createChannelStore`에 넘긴다.
   - HTTP는 TS `fetch` 셸이 맡고 10초 시간 제한을 셸에 둔다(`timedOut`). 취소는 셸로 전해지지 않고 늦은 응답은 버린다(라이브러리 결정 0043)
   - TS `AuthService` 인터페이스는 두더지 `link-lookup`도 쓰므로 남기고, 셸 어댑터(`authServiceShell`)로 감싼다
5. 웹의 `BrowserTime`과 두더지 입구 `moleHandle`은 포트가 아니므로 BridgeJS로 남긴다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 웹만 손 래퍼로 포트를 계속 부른다 | 0.3.0이 정한 길과 다르고, Swift·JS 값 해석을 손으로 계속 맞춰야 한다. Android 전환 때 같은 일을 또 한다 |
| 포트 시그니처는 두고 웹 쪽 감싸개 프로토콜만 `ShellProvided`로 만든다 | 같은 포트를 두 번 정의하게 된다. 플랫폼마다 오류 모양이 달라진다 |
| `ClipboardResult` 같은 결과 값을 유지하고 오류는 통로 실패만 던진다 | 같은 실패를 두 경로(결과·오류)로 알리게 되어 호출 지점이 두 번 분기한다 |

#### 결과

- 얻는 것: 포트 계약을 고치면 Swift 프록시와 TS 셸 타입이 함께 바뀐다. 웹 손 래퍼 7개 파일이 사라진다. Android도 같은 프록시로 채널에 올릴 수 있다.
- 비용: 동기였던 기록 저장소가 async가 되어 쓰기 순서를 직접 지켜야 한다. iOS·맥·Android 구현과 테스트 시그니처가 바뀐다. 웹 HTTP 요청은 core 작업이 취소돼도 브라우저에서 끝까지 간다.

#### 관련

ADR-0023(결정 5를 대체), carti-RIBs-Swift 결정 0043, #364
