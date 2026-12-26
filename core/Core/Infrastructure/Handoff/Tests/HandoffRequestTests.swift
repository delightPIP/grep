import CommonDomain
import HandoffData
import HandoffDomain
import HandoffInfrastructure
import ItemDomain
import NetworkInfrastructure
import NetworkTesting
import Testing

/// 넘기기 요청의 본문과 응답 해석, 복사 측정 이벤트(COM-008, #105).
@MainActor
struct HandoffRequestTests {
    private let transport = FakeHTTPTransport()
    private let eventTransport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var eventAPI: RemoteAPI { RemoteAPI(httpTransport: eventTransport, tokenProvider: tokens) }
    private var repository: HandoffRepositoryImpl {
        HandoffRepositoryImpl(remote: HandoffRemoteDataSourceImpl(api: api, eventAPI: eventAPI))
    }

    @Test func 번호를줬을때_넘길글을받으면_받은순서와서버글자수를그대로돌려주는지() async {
        // given
        let repository = repository
        let json = #"{"text":"글","charCount":442,"missingSummaryCount":1,"#
            + #""items":[{"number":30,"title":"자료 30"},{"number":25,"title":"자료 25"}]}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await repository.compose(numbers: [30, 25]) }

        // then
        #expect(transport.requests == [HTTPRequest(
            method: .post, path: "/handoff",
            headers: ["Authorization": "Bearer tok", "Content-Type": "application/json"],
            body: #"{"numbers":[30,25]}"#
        )])
        #expect(outcome == .composed(HandoffResult(
            items: [ItemRef(number: 30, title: "자료 30"), ItemRef(number: 25, title: "자료 25")],
            charCount: 442, missingSummaryCount: 1, text: "글"
        )))
    }

    @Test func 묶음이름을줬을때_넘길글을받으면_빠진건수를함께돌려주는지() async {
        // given
        let repository = repository
        let json = #"{"text":"글","charCount":1,"items":[{"number":140,"title":"자료 140"}],"#
            + #""missingSummaryCount":0,"bundle":"pay","removedCount":1}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await repository.compose(bundle: "pay") }

        // then
        #expect(outcome == .composed(HandoffResult(
            items: [ItemRef(number: 140, title: "자료 140")], bundle: "pay", removedCount: 1,
            charCount: 1, missingSummaryCount: 0, text: "글"
        )))
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"code":"not_found","numbers":[25]}"#, status: 404), HandoffOutcome.notFound(numbers: [25])),
        (.json(#"{"code":"session_expired"}"#, status: 401), .sessionExpired),
        (.json(#"{"code":"internal"}"#, status: 500), .failed(.serverError)),
        (.json(#"{"code":"invalid_request"}"#, status: 400), .failed(.serverError)),
        (.json("{}"), .failed(.serverError)),
        (.json("{}", status: 404), .failed(.serverError)),
        (.failure(.unreachable), .failed(.disconnected)),
        (.failure(.timedOut), .failed(.timedOut)),
    ])
    func 넘길글을받지못할때_번호로부르면_이유를나눠돌려주는지(reply: FakeHTTPTransport.Reply, expected: HandoffOutcome) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(reply) { await repository.compose(numbers: [25]) }

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [(HandoffMethod.pick, "pick"), (.pipe, "pipe"), (.bundle, "bundle")])
    func 복사했을때_보고하면_방법과번호를이벤트본문에담는지(method: HandoffMethod, name: String) async {
        // given
        let repository = repository

        // when
        await eventTransport.exchange(.json("", status: 204)) { await repository.reportCopied(numbers: [30, 25], method: method) }

        // then
        let event = eventTransport.requests.first
        #expect(event?.method == .post)
        #expect(event?.path == "/events")
        #expect(event?.body?.contains(#""name":"handoff_copied""#) == true)
        #expect(event?.body?.contains(#""method":"\#(name)""#) == true)
        #expect(event?.body?.contains(#""numbers":[30,25]"#) == true)
    }

    @Test func 로그인하지않았을때_넘기거나보고하면_요청을보내지않는지() async {
        // given
        let repository = repository
        tokens.token = nil

        // when
        let numbers = await repository.compose(numbers: [1])
        let bundle = await repository.compose(bundle: "pay")
        await repository.reportCopied(numbers: [1], method: .pick)

        // then
        #expect(numbers == .sessionExpired)
        #expect(bundle == .sessionExpired)
        #expect(transport.requests.isEmpty)
        #expect(eventTransport.requests.isEmpty)
    }
}
