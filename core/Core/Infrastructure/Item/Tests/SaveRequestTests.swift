import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing

/// 저장·업로드 자리 요청의 본문과 응답 해석(ARC-005, COM-001, COM-004, COM-005).
@MainActor
struct SaveRequestTests {
    private nonisolated static let itemJSON = #"{"number":30,"kind":"link","title":"텀블러","source":"example.com","status":"received","#
        + #""blockedReason":null,"listSummary":null,"summarySource":null,"partialNote":null,"tags":[],"matchedIn":null,"#
        + #""savedAt":"2026-11-27T11:00:00+09:00"}"#
    private nonisolated static let item = ItemSummary(
        number: 30, kind: .link, title: "텀블러", source: "example.com", status: .received, tags: [],
        savedAt: "2026-11-27T11:00:00+09:00"
    )

    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var repository: SaveRepositoryImpl { SaveRepositoryImpl(remote: SaveRemoteDataSourceImpl(api: api), keys: SaveKeySourceImpl()) }

    @Test(arguments: [
        (SaveRequest.link(url: "https://example.com/a"), ["\"kind\":\"link\"", #""url":"https:\/\/example.com\/a""#]),
        (.text("줄\n바꿈"), ["\"kind\":\"text\"", #""text":"줄\n바꿈""#]),
        (.file(uploadID: "up-1"), ["\"kind\":\"file\"", #""uploadId":"up-1""#]),
    ])
    func 저장할것이있을때_저장하면_토큰과종류별본문을보내는지(request: SaveRequest, parts: [String]) async {
        // given
        let repository = repository

        // when
        _ = await transport.exchange(.json(#"{"result":"saved","item":\#(Self.itemJSON)}"#, status: 201)) {
            await repository.save(request, idempotencyKey: "key-1")
        }

        // then
        #expect(transport.requests.first?.method == .post)
        #expect(transport.requests.first?.headers["Authorization"] == "Bearer tok")
        #expect(parts.allSatisfy { transport.requests.first?.body?.contains($0) == true })
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"result":"saved","item":\#(SaveRequestTests.itemJSON)}"#, status: 201), SaveOutcome.saved(SaveRequestTests.item)),
        (.json(#"{"result":"inTrash","item":\#(SaveRequestTests.itemJSON)}"#), .inTrash(SaveRequestTests.item)),
        (.json(#"{"code":"session_expired"}"#, status: 401), .sessionExpired),
        (.json(#"{"code":"text_too_large","bytes":2200000}"#, status: 413), .failed(.textTooLarge(bytes: 2_200_000, limitMegabytes: 2))),
        (.json(#"{"code":"unsupported_format","fileExtension":"zip"}"#, status: 415), .failed(.unsupportedFormat(fileExtension: "zip"))),
        (.json("", status: 500), .failed(.serverError)),
        (.failure(.unreachable), .failed(.disconnected)),
        (.failure(.timedOut), .failed(.timedOut)),
    ])
    func 저장응답이올때_저장하면_결과와실패이유를나눠돌려주는지(reply: FakeHTTPTransport.Reply, expected: SaveOutcome) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(reply) { await repository.save(.text("글"), idempotencyKey: "key-1") }

        // then
        #expect(outcome == expected)
    }

    @Test func 파일이20MB를넘을때_업로드자리를받으면_파일이름과크기를담아실패하는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(
            .json(#"{"code":"file_too_large","fileName":"영상.mov","bytes":30000000}"#, status: 413)
        ) { await repository.createUpload(fileName: "영상.mov", size: 30_000_000) }

        // then
        #expect(transport.requests.first?.body?.contains(#""fileName":"영상.mov""#) == true)
        #expect(transport.requests.first?.body?.contains(#""size":30000000"#) == true)
        #expect(outcome == .failed(.tooLarge(fileName: "영상.mov", bytes: 30_000_000)))
    }

    @Test func 여러건을저장할때_토큰은한번만받아모든건에쓰는지() async {
        // given
        let repository = repository
        let saved = FakeHTTPTransport.Reply.json(#"{"result":"saved","item":\#(Self.itemJSON)}"#, status: 201)

        // when
        let outcome = await transport.exchange(saved, saved) {
            await repository.save([.save(.text("가")), .save(.text("나"))]) { _, _ in true }
        }

        // then
        #expect(outcome == .finished(SaveTally(saved: 2)))
        #expect(tokens.requestCount == 1)
        #expect(transport.requests.map { $0.headers["Authorization"] } == ["Bearer tok", "Bearer tok"])
    }

    @Test func 로그인하지않았을때_저장하면_요청없이세션만료인지() async {
        // given
        let repository = repository
        tokens.token = nil

        // when
        let saved = await repository.save(.text("글"), idempotencyKey: "key-1")
        let upload = await repository.createUpload(fileName: "a.pdf", size: 1)
        let batch = await repository.save([.save(.text("글"))]) { _, _ in true }

        // then
        #expect(saved == .sessionExpired)
        #expect(upload == .sessionExpired)
        #expect(batch == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
