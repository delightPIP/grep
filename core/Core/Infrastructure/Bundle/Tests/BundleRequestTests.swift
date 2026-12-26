import BundleData
import BundleDomain
import BundleInfrastructure
import ItemDomain
import NetworkInfrastructure
import NetworkTesting
import Testing

/// 묶음 요청의 경로·본문과 응답 해석(ARC-003). 화면은 UseCase 결과만 보므로 서버 계약은 여기서 확인한다.
@MainActor
struct BundleRequestTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var repository: BundleRepositoryImpl { BundleRepositoryImpl(remote: BundleRemoteDataSourceImpl(api: api)) }

    @Test func 묶음이있을때_목록을받으면_이름과건수를돌려주는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"bundles":[{"name":"pay","count":2},{"name":"empty","count":0}]}"#)) {
            await repository.list()
        }

        // then
        #expect(outcome == .success([BundleEntry(name: "pay", count: 2), BundleEntry(name: "empty", count: 0)]))
        #expect(transport.requests.last?.method == .get)
        #expect(transport.requests.last?.path == "/bundles")
        #expect(transport.requests.last?.headers["Authorization"] == "Bearer tok")
    }

    @Test(arguments: [
        ("결제조사", nil, "/bundles/%EA%B2%B0%EC%A0%9C%EC%A1%B0%EC%82%AC?limit=10"),
        ("pay", "c2", "/bundles/pay?limit=10&cursor=c2"),
    ] as [(String, String?, String)])
    func 묶음안자료를받을때_한쪽을부르면_이름과커서를경로에넣는지(name: String, cursor: String?, path: String) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"name":"\#(name)","total":11,"items":[],"nextCursor":"c3"}"#)) {
            await repository.page(name: name, limit: 10, cursor: cursor)
        }

        // then
        #expect(outcome == .success(BundlePage(name: name, total: 11, items: [], nextCursor: "c3")))
        #expect(transport.requests.last?.path == path)
    }

    @Test func 자료를고른뒤_묶음에넣으면_번호를본문으로보내는지() async {
        // given
        let repository = repository

        // when
        _ = await transport.exchange(.json(#"{"name":"pay","count":3,"alreadyCount":1}"#)) {
            await repository.add(name: "pay", numbers: [131, 140])
        }

        // then
        #expect(transport.requests.last?.method == .post)
        #expect(transport.requests.last?.path == "/bundles/pay/items")
        #expect(transport.requests.last?.body == #"{"numbers":[131,140]}"#)
    }

    @Test func 서버가이름규칙위반으로답할때_넣으면_이름규칙이유로거절하는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"code":"invalid_bundle_name","reason":"reserved"}"#, status: 400)) {
            await repository.add(name: "pay", numbers: [131])
        }

        // then
        #expect(outcome == .rejected(.invalidName(.reserved)))
    }

    @Test func 묶음에든자료일때_빼면_남은건수를돌려주는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"count":4}"#)) {
            await repository.remove(name: "pay", numbers: [140, 131])
        }

        // then
        #expect(outcome == .success(4))
        #expect(transport.requests.last?.path == "/bundles/pay/items/remove")
        #expect(transport.requests.last?.body == #"{"numbers":[140,131]}"#)
    }

    /// 서버와 계약(openapi)은 `not_in_bundle`을 404로 준다. 400으로 와도 같게 읽는다.
    @Test(arguments: [400, 404])
    func 묶음에없는번호일때_빼면_상태코드와상관없이묶음에없음으로거절하는지(status: Int) async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json(#"{"code":"not_in_bundle","numbers":[99]}"#, status: status)) {
            await repository.remove(name: "pay", numbers: [99])
        }

        // then
        #expect(outcome == .rejected(.notInBundle(numbers: [99])))
    }

    @Test func 묶음이있을때_지우면_묶음지우기를요청하는지() async {
        // given
        let repository = repository

        // when
        let outcome = await transport.exchange(.json("", status: 204)) { await repository.delete(name: "pay") }

        // then
        #expect(outcome == .success(true))
        #expect(transport.requests.last?.method == .delete)
        #expect(transport.requests.last?.path == "/bundles/pay")
    }

    @Test func 로그인하지않았을때_묶음을부르면_요청없이세션만료인지() async {
        // given
        let repository = repository
        tokens.token = nil

        // when
        let list = await repository.list()
        let page = await repository.page(name: "pay", limit: 10, cursor: nil)
        let deleted = await repository.delete(name: "pay")
        let added = await repository.add(name: "pay", numbers: [1])
        let removed = await repository.remove(name: "pay", numbers: [1])

        // then
        #expect(list == .sessionExpired)
        #expect(page == .sessionExpired)
        #expect(deleted == .sessionExpired)
        #expect(added == .sessionExpired)
        #expect(removed == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
