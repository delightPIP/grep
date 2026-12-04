### ADR-0026 Android 플랫폼 포트는 Kotlin 셸로 구현하고, 공유 저장은 화면 없는 채널 세션으로 하며, swift-java를 뺀다
- 상태: 채택
- 날짜: 2026-12-04
- 영역: Android

> **요약** Android 플랫폼 포트 다섯 개(인증, HTTP, 클립보드, 파일, 기록)와 공유 실패함을 bridge-gen이 만든 Kotlin `<Port>Shell`로 구현하고, Swift는 웹처럼 `<Port>ChannelProxy`로 앱 채널 위에서 부른다. 공유 실패함(`ShareFailureInbox`)도 core에서 `ShellProvided`로 바꾼다. 공유 저장 작업은 앱 화면 없이 채널 세션을 하나 따로 열어 같은 셸을 쓴다. swift-java 핸들 7개와 Swift 포트 어댑터 5개를 지우고 swift-java 의존을 뺀다.

#### 배경

ADR-0025로 Android 화면은 앱 채널로 옮겼지만 포트는 swift-java 핸들(`*Handle.swift`)과 요청 id로 짝을 맞추는 Swift 어댑터(`AndroidHTTPTransport` 등)로 남았다. 웹은 ADR-0024로 포트를 채널 셸로 옮겼다. 공유 저장 작업(`ShareSaveWorker`)은 앱 화면이 없을 때도 돌아 앱 채널을 쓸 수 없다. 공유 실패함은 core 포트지만 `take()`가 동기라 채널로 부를 수 없었다(#364 4-2).

#### 결정

1. core `ShareFailureInbox`는 `ShellProvided`를 따르고 `take()`는 `async throws(ShareFailureInboxError)`다. 오류는 `cancelled`, `unavailable`이고 통로 실패는 `unavailable`이다. 터미널은 꺼내지 못하면 알리지 않고 계속한다.
2. Kotlin `:bridge`의 포트 클래스는 생성된 셸 인터페이스를 구현한다(`HttpUrlConnectionTransport`, `AndroidAuthPort`, `AndroidClipboardPort`, `AndroidFilePort`, `SharedPrefsHistoryStore`, `JsonShareFailureInbox`). 백그라운드에서 `reply`를 불러도 생성 스토어가 메인 스레드로 넘긴다.
3. `SwiftBridge.start`는 포트 셸을 `AppChannel.useShell`로 앱 채널 스토어에 넘긴다. Swift `nativeStart`는 `ChannelPorts.platform(on:)`으로 여섯 프록시를 만든다. 단독 실행 앱은 셸 없이 띄운다.
4. 공유 저장은 세션 id마다 Swift `Channel`과 Kotlin `ChannelStore`를 하나씩 둔다. JNI는 `nativeShareSave`·`nativeShareChannelReceive`·`nativeShareStop`과 Kotlin 정적 메서드 `onShareChannelMessage`·`onShareSaveResult`를 쓴다. 결과는 지금처럼 `ShareSaveEncoder` JSON이다.
5. Swift가 호출을 취소해도 Kotlin의 요청·업로드는 끝까지 가고, 늦은 응답은 Swift 채널이 버린다(라이브러리 결정 0043). 파일 `readText`와 `signOutEverywhere`는 지금 Android 동작(`missingFile`, 이 기기 로그아웃)을 그대로 둔다.
6. swift-java 의존(`SwiftJava`, `JExtractSwiftPlugin`, `swift-java.config`, swiftkit-core jar, `libSwiftJava.so`)을 뺀다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 공유 실패함만 손 JNI 콜백(Swift가 Kotlin `takeShareFailures()`를 부름)으로 둔다 | core·iOS는 그대로지만 채널 밖에 손으로 짠 통로가 남는다. carti-RIBs 규칙과 다르다 |
| 공유 저장을 앱 채널(`AppChannel`)에 얹는다 | 작업자는 앱 화면 없이 돈다. 앱이 멈추면 채널이 내려가 저장이 끊긴다 |
| 공유 저장만 swift-java 핸들로 남긴다 | swift-java 의존과 동적 라이브러리·jar 빌드 단계를 계속 들고 있어야 한다 |
| 포트 클래스를 두고 셸 감싸개만 새로 둔다 | 요청 id 짝맞춤 코드가 Kotlin·Swift 양쪽에 남는다. 웹과 구조가 달라진다 |

#### 결과

- 얻는 것: 포트 계약을 고치면 Kotlin 셸 인터페이스가 함께 바뀐다. Swift 포트 어댑터·핸들 12개 파일과 swift-java 빌드 단계가 사라진다. 웹과 Android가 같은 프록시를 쓴다.
- 비용: HTTP·업로드를 Swift에서 취소해도 네트워크 요청은 끝까지 간다. HTTP 응답 본문이 JSON 숫자 배열로 오간다. 공유 저장 세션마다 채널을 하나 더 연다. 기존 Swift 어댑터 테스트 3개를 지우고 Kotlin 셸 테스트로 바꿨다.

#### 관련

ADR-0024, ADR-0025(결정 6을 대체), carti-RIBs-Swift 결정 0043, #364
