import CommonData
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 서버 API 요청 하나: 토큰, 요청 모양, 오류 나누기, JSON 읽기(ACC-001 규칙 6·7, COM-010).
@MainActor
struct RemoteAPITests {
    private struct Body: Decodable, Equatable {
        let count: Int
    }

    private struct Request: Encodable {
        let numbers: [Int]
    }

    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    /// 결과나 오류 하나로 모은다.
    private func fetch(_ reply: FakeHTTPTransport.Reply) async -> Result<Body, RemoteDataSourceError>? {
        let api = api
        return await transport.exchange(reply) { await Self.result { () async throws(RemoteDataSourceError) in try await api.fetch("/me") } }
    }

    private static func result<Value>(
        _ call: () async throws(RemoteDataSourceError) -> Value
    ) async -> Result<Value, RemoteDataSourceError> {
        do {
            return .success(try await call())
        } catch {
            return .failure(error)
        }
    }

    // MARK: 요청

    @Test func 본문이없을때_부르면_토큰만붙여보내고응답을읽는지() async {
        // given
        let reply = FakeHTTPTransport.Reply.json(#"{"count":3}"#)

        // when
        let result = await fetch(reply)

        // then
        #expect(result == .success(Body(count: 3)))
        #expect(transport.requests == [HTTPRequest(method: .get, path: "/me", headers: ["Authorization": "Bearer tok"])])
    }

    @Test func 본문과머리글이있을때_부르면_JSON으로보내고머리글을함께붙이는지() async {
        // given
        let api = api

        // when
        _ = await transport.exchange(.json("", status: 204)) {
            _ = try? await api.send(.post, "/items/trash", body: Request(numbers: [1, 2]), headers: ["Idempotency-Key": "k"])
        }

        // then
        #expect(transport.requests == [HTTPRequest(
            method: .post, path: "/items/trash",
            headers: ["Authorization": "Bearer tok", "Content-Type": "application/json", "Idempotency-Key": "k"],
            body: #"{"numbers":[1,2]}"#
        )])
    }

    // MARK: 토큰

    @Test func 부를때마다_토큰을새로받아붙이는지() async {
        // given
        _ = await fetch(.json(#"{"count":1}"#))
        tokens.token = "tok-2"

        // when
        _ = await fetch(.json(#"{"count":1}"#))

        // then
        #expect(transport.requests.map { $0.headers["Authorization"] } == ["Bearer tok", "Bearer tok-2"])
        #expect(tokens.requestCount == 2)
    }

    @Test(arguments: [(nil, RemoteDataSourceError.sessionExpired), (AccessTokenError.unavailable, .loginUnavailable)])
    func 토큰이없을때_부르면_요청하지않고이유를나누는지(failure: AccessTokenError?, expected: RemoteDataSourceError) async {
        // given
        tokens.token = nil
        tokens.failure = failure
        let api = api

        // when
        let result: Result<Body, RemoteDataSourceError> = await Self.result { () async throws(RemoteDataSourceError) in
            try await api.fetch("/me")
        }

        // then
        #expect(result == .failure(expected))
        #expect(transport.requests.isEmpty)
    }

    @Test(arguments: ["tok", nil], [nil, AccessTokenError.unavailable])
    func 토큰을받는사이작업이취소됐을때_부르면_요청도만료도아닌취소인지(token: String?, failure: AccessTokenError?) async {
        // given: 화면을 뗀 뒤 늦게 온 토큰 답으로 만료를 알리면 안 된다
        tokens.token = token
        tokens.failure = failure
        tokens.onRequest = { withUnsafeCurrentTask { $0?.cancel() } }
        let api = api

        // when
        let result: Result<Body, RemoteDataSourceError> = await Task { @MainActor in
            await Self.result { () async throws(RemoteDataSourceError) in try await api.fetch("/me") }
        }.value

        // then
        #expect(result == .failure(.cancelled))
        #expect(transport.requests.isEmpty)
    }

    @Test func 계정에고정했을때_여러번부르면_처음받은토큰하나만쓰는지() async throws {
        // given
        let pinned = try await api.pinnedToCurrentAccount()
        tokens.token = "other-account"

        // when
        for _ in 1...2 {
            await transport.exchange(.json(#"{"count":1}"#)) { _ = try? await pinned.fetch("/me") as Body }
        }

        // then
        #expect(transport.requests.map { $0.headers["Authorization"] } == ["Bearer tok", "Bearer tok"])
        #expect(tokens.requestCount == 1)
    }

    // MARK: 오류

    @Test(arguments: [
        (HTTPTransportError.cancelled, RemoteDataSourceError.cancelled),
        (.unreachable, .unreachable),
        (.timedOut, .timedOut),
    ])
    func 응답을받지못할때_부르면_이유를나누는지(failure: HTTPTransportError, expected: RemoteDataSourceError) async {
        // given, when
        let result = await fetch(.failure(failure))

        // then
        #expect(result == .failure(expected))
    }

    @Test func 서버가세션만료로답할때_부르면_다른401과나누는지() async {
        // given, when
        let expired = await fetch(.json(#"{"code":"session_expired"}"#, status: 401))
        let unauthorized = await fetch(.json(#"{"code":"unauthorized"}"#, status: 401))

        // then
        #expect(expired == .failure(.sessionExpired))
        #expect(unauthorized == .failure(.rejected(.unauthorized, ErrorDTO(code: "unauthorized"))))
    }

    @Test(arguments: [
        (400, RemoteRejection.badRequest), (404, .notFound), (413, .tooLarge), (415, .unsupportedFormat),
        (429, .other), (500, .other), (302, .other),
    ])
    func 서버가거절할때_부르면_상태코드를갈래로나누고이유를읽는지(status: Int, expected: RemoteRejection) async {
        // given
        let json = #"{"code":"c","reason":"r","numbers":[9],"fileName":"a","bytes":3,"fileExtension":"zip"}"#

        // when
        let result = await fetch(.json(json, status: status))

        // then
        #expect(result == .failure(.rejected(expected, ErrorDTO(
            code: "c", reason: "r", numbers: [9], fileName: "a", bytes: 3, fileExtension: "zip"
        ))))
    }

    @Test(arguments: ["", "오류", "[]"])
    func 거절이유를읽을수없을때_부르면_빈이유로거절인지(json: String) async {
        // given, when
        let result = await fetch(.json(json, status: 500))

        // then
        #expect(result == .failure(.rejected(.other, ErrorDTO())))
    }

    @Test(arguments: ["", "{}", #"{"count":"셋"}"#])
    func 응답이계약과다를때_부르면_읽을수없음인지(json: String) async {
        // given, when
        let result = await fetch(.json(json))

        // then
        #expect(result == .failure(.invalidResponse))
    }
}

/// 경로에 넣는 값의 퍼센트 인코딩(RFC 3986).
struct PercentEncodingTests {
    @Test(arguments: [
        ("abc-._~019", "abc-._~019"), ("c 2", "c%202"), ("결제", "%EA%B2%B0%EC%A0%9C"),
        ("+09:00", "%2B09%3A00"), ("a/b?c=d&e", "a%2Fb%3Fc%3Dd%26e"), ("\n", "%0A"),
    ])
    func 경로에넣을값일때_인코딩하면_안전한글자만남기는지(raw: String, expected: String) {
        // given, when
        let encoded = raw.percentEncoded

        // then
        #expect(encoded == expected)
    }
}
