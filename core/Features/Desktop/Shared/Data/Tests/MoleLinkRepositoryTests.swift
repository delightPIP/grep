import DesktopData
import DesktopDomain
import GrepCore
import GrepCoreTesting
import Testing

/// #336 1부: `GET /items/lookup`(openapi `lookupLink`, COM-003 규칙 5).
@MainActor
struct MoleLinkRepositoryTests {
    private let transport = FakeHTTPTransport()
    private let auth = FakeAuthService(token: "tok")

    private func lookUp(_ link: String, status: Int, json: String = "{}") async -> MoleLinkLookup {
        let repository = MoleLinkRepositoryImpl(transport: transport, authService: auth)
        let task = Task { await repository.lookUp(link) }
        await runCurrent()
        transport.respond(status: status, json: json)
        return await task.value
    }

    @Test func 같은링크가있을때_확인하면_saved인지() async {
        // when
        let found = await lookUp("https://example.com/a?b=1&c=2", status: 200, json: #"{"number":48}"#)

        // then
        #expect(found == .saved)
        #expect(transport.requests.first?.method == .get)
        #expect(transport.requests.first?.path == "/items/lookup?link=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1%26c%3D2")
        #expect(transport.requests.first?.headers["Authorization"] == "Bearer tok")
    }

    @Test func 없거나휴지통에있을때_확인하면_notSaved인지() async {
        // when
        let found = await lookUp("https://example.com/a", status: 404)

        // then
        #expect(found == .notSaved)
    }

    @Test func 서버가실패했을때_확인하면_unknown인지() async {
        // when
        let found = await lookUp("https://example.com/a", status: 500)

        // then
        #expect(found == .unknown)
    }

    @Test func 서버에닿지못할때_확인하면_unknown인지() async {
        // given
        let repository = MoleLinkRepositoryImpl(transport: transport, authService: auth)
        let task = Task { await repository.lookUp("https://example.com/a") }
        await runCurrent()

        // when
        transport.respond(.failure(.unreachable))

        // then
        #expect(await task.value == .unknown)
    }

    @Test func 로그인하지않았을때_확인하면_요청없이unknown인지() async {
        // given
        auth.token = nil
        let repository = MoleLinkRepositoryImpl(transport: transport, authService: auth)

        // when
        let found = await repository.lookUp("https://example.com/a")

        // then
        #expect(found == .unknown)
        #expect(transport.requests.isEmpty)
    }
}
