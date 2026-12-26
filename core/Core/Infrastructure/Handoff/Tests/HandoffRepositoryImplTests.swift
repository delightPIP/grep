import HandoffData
import HandoffDomain
import HandoffInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 넘길 글 API 응답 → 넘기기 결과, 측정 이벤트 전송(COM-008, #105).
@MainActor
struct HandoffRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var eventAPI: RemoteAPI { RemoteAPI(httpTransport: eventTransport, tokenProvider: tokens) }
    private let eventTransport = FakeHTTPTransport()

    @Test func 묶음이없을때_묶음을넘기면_묶음없음으로돌려주는지() async {
        // given
        let repository = HandoffRepositoryImpl(remote: HandoffRemoteDataSourceImpl(api: api, eventAPI: eventAPI))
        let result = HandoffBox()

        // when
        let task = Task { result.outcome = await repository.compose(bundle: "pay") }
        await runCurrent()
        transport.respond(status: 404, json: "{}")
        await task.value

        // then
        #expect(result.outcome == .bundleNotFound)
        #expect(transport.requests.first?.body == #"{"bundle":"pay"}"#)
    }

    @Test func 복사했을때_보고하면_이벤트전송으로보내는지() async {
        // given
        let repository = HandoffRepositoryImpl(remote: HandoffRemoteDataSourceImpl(api: api, eventAPI: eventAPI))

        // when
        let task = Task { await repository.reportCopied(numbers: [3], method: .pick) }
        await runCurrent()
        eventTransport.respond(status: 204, json: "")
        await task.value

        // then
        #expect(transport.requests.isEmpty)
        #expect(eventTransport.requests.first?.path == "/events")
        #expect(eventTransport.requests.first?.body?.contains(#""method":"pick""#) == true)
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class HandoffBox {
    var outcome: HandoffOutcome = .cancelled
}
