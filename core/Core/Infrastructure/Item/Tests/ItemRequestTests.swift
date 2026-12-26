import CommonDomain
import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing

/// 자세히 보기·고치기·휴지통·가져오기·샘플 요청의 경로·본문과 응답 해석(ARC-002·004·008·010·011, #127).
@MainActor
struct ItemRequestTests {
    private nonisolated static let item = ItemSummary(
        number: 131, kind: .link, title: "자료 131", source: "example.com", status: .ready, tags: [],
        savedAt: "2026-11-27T10:00:00+09:00"
    )
    private nonisolated static let itemJSON = #"{"number":131,"kind":"link","title":"자료 131","source":"example.com","status":"ready","#
        + #""tags":[],"savedAt":"2026-11-27T10:00:00+09:00"}"#

    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }
    private var items: ItemRepositoryImpl { ItemRepositoryImpl(remote: ItemRemoteDataSourceImpl(api: api)) }
    private var trash: TrashRepositoryImpl { TrashRepositoryImpl(remote: TrashRemoteDataSourceImpl(api: api)) }
    private var imports: ImportRepositoryImpl { ImportRepositoryImpl(remote: ImportRemoteDataSourceImpl(api: api)) }
    private var samples: SampleRepositoryImpl { SampleRepositoryImpl(remote: SampleRemoteDataSourceImpl(api: api)) }

    // MARK: 자세히 보기

    @Test func 본문이있는자료일때_자세히보기를받으면_모든칸을채우는지() async {
        // given
        let items = items
        let json = #"{"item":\#(Self.itemJSON),"handoffSummary":"넘길 요약","allTags":["결제","sdk"],"bundles":["pay"],"#
            + #""bodyLength":3420,"body":"본문","bodyFromImage":false,"originalUrl":null,"previewUrl":null,"url":"https://example.com/a"}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await items.detail(number: 131) }

        // then
        #expect(transport.requests.last?.method == .get)
        #expect(transport.requests.last?.path == "/items/131")
        #expect(outcome == .detail(ItemDetail(
            item: Self.item, url: "https://example.com/a", handoffSummary: "넘길 요약", allTags: ["결제", "sdk"],
            bundles: ["pay"], bodyLength: 3420, body: "본문", bodyFromImage: false, originalUrl: nil, previewUrl: nil
        )))
    }

    @Test func 본문이없는자료일때_자세히보기를받으면_빈칸을nil로두는지() async {
        // given
        let items = items
        let json = #"{"item":\#(Self.itemJSON),"handoffSummary":null,"allTags":[],"bundles":[],"bodyLength":null,"#
            + #""body":null,"bodyFromImage":false,"originalUrl":null,"previewUrl":null}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await items.detail(number: 131) }

        // then
        #expect(outcome == .detail(ItemDetail(
            item: Self.item, url: nil, handoffSummary: nil, allTags: [], bundles: [], bodyLength: nil, body: nil,
            bodyFromImage: false, originalUrl: nil, previewUrl: nil
        )))
    }

    // MARK: 고치기

    @Test(arguments: [
        ("새 제목", nil, #"{"title":"새 제목"}"#), (nil, "직접 쓴 요약", #"{"summary":"직접 쓴 요약"}"#),
    ] as [(String?, String?, String)])
    func 한칸만바꿨을때_고치면_안바꾼칸은본문에넣지않는지(title: String?, summary: String?, body: String) async {
        // given: 안 바꾼 칸을 보내면 서버가 그 값을 사용자가 고친 것으로 굳힌다(ARC-004)
        let items = items

        // when
        let outcome = await transport.exchange(.json(Self.itemJSON)) {
            await items.revise(number: 131, title: title, summary: summary, removeTags: nil)
        }

        // then
        #expect(transport.requests.last?.method == .patch)
        #expect(transport.requests.last?.path == "/items/131")
        #expect(transport.requests.last?.body == body)
        #expect(outcome == .revised(Self.item))
    }

    // MARK: 휴지통

    @Test func 번호가여럿일때_버리면_번호를본문으로보내는지() async {
        // given
        let trash = trash

        // when
        _ = await transport.exchange(.json(#"{"items":[]}"#)) { await trash.trash(numbers: [1, 2, 3]) }

        // then
        #expect(transport.requests.last?.method == .post)
        #expect(transport.requests.last?.path == "/items/trash")
        #expect(transport.requests.last?.body == #"{"numbers":[1,2,3]}"#)
    }

    @Test func 휴지통에자료가있을때_목록을받으면_남은날과다음쪽을돌려주는지() async {
        // given
        let trash = trash
        let json = #"{"items":[{"item":\#(Self.itemJSON),"trashedAt":"2026-11-27T01:00:00Z","daysLeft":30}],"total":2,"nextCursor":"c2"}"#

        // when
        let outcome = await transport.exchange(.json(json)) { await trash.list(limit: 20, cursor: "c1") }

        // then
        #expect(transport.requests.last?.method == .get)
        #expect(transport.requests.last?.path == "/items/trash?limit=20&cursor=c1")
        #expect(outcome == .page(
            total: 2, items: [TrashEntry(item: Self.item, trashedAt: "2026-11-27T01:00:00Z", daysLeft: 30)], nextCursor: "c2"
        ))
    }

    @Test func 휴지통에자료가있을때_비우면_지운건수를돌려주는지() async {
        // given
        let trash = trash

        // when
        let outcome = await transport.exchange(.json(#"{"count":3}"#)) { await trash.empty() }

        // then
        #expect(transport.requests.last?.method == .delete)
        #expect(transport.requests.last?.path == "/items/trash")
        #expect(outcome == .emptied(count: 3))
    }

    // MARK: 가져오기와 샘플

    @Test func 북마크글이있을때_가져오기를시작하면_글을본문으로보내고진행을돌려주는지() async {
        // given
        let imports = imports
        let json = #"{"id":"job-1","state":"running","total":3,"done":0,"saved":0,"skipped":0,"failed":0,"overLimit":0,"failedUrls":[]}"#

        // when
        let outcome = await transport.exchange(.json(json, status: 202)) {
            await imports.start(html: "<A HREF=\"https://example.com\">예</A>")
        }

        // then
        #expect(transport.requests.last?.method == .post)
        #expect(transport.requests.last?.path == "/imports")
        #expect(transport.requests.last?.body == #"{"html":"<A HREF=\"https:\/\/example.com\">예<\/A>"}"#)
        #expect(outcome == .status(ImportStatus(
            id: "job-1", isFinished: false, total: 3, done: 0, saved: 0, skipped: 0, failed: 0, overLimit: 0, failedUrls: []
        )))
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"code":"import_too_large","bytes":9700000}"#, status: 413), ImportOutcome.tooLarge(bytes: 9_700_000)),
        (.failure(.unreachable), .failed(.disconnected)),
        (.json("{}", status: 404), .notFound),
    ])
    func 가져오기를시작하지못할때_부르면_이유를나눠돌려주는지(reply: FakeHTTPTransport.Reply, expected: ImportOutcome) async {
        // given
        let imports = imports

        // when
        let outcome = await transport.exchange(reply) { await imports.start(html: "<A>") }

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [
        (FakeHTTPTransport.Reply.json(#"{"firstNumber":1,"lastNumber":8}"#), SampleSaveOutcome.saved(firstNumber: 1, lastNumber: 8, created: false)),
        (.json("{}", status: 500), .failed(.serverError)),
    ])
    func 샘플을이미받았거나실패했을때_저장하면_새로만들지않음과실패를나누는지(
        reply: FakeHTTPTransport.Reply, expected: SampleSaveOutcome
    ) async {
        // given
        let samples = samples

        // when
        let outcome = await transport.exchange(reply) { await samples.save() }

        // then
        #expect(transport.requests.last?.method == .post)
        #expect(outcome == expected)
    }

    @Test func 로그인하지않았을때_자료를다루면_요청없이세션만료인지() async {
        // given
        let (items, trash, imports, samples) = (items, trash, imports, samples)
        tokens.token = nil

        // when
        let detail = await items.detail(number: 1)
        let revised = await items.revise(number: 1, title: "a", summary: nil, removeTags: nil)
        let trashed = await trash.trash(numbers: [1])
        let restored = await trash.restore(numbers: [1])
        let page = await trash.list(limit: 20, cursor: nil)
        let emptied = await trash.empty()
        let started = await imports.start(html: "<A>")
        let status = await imports.status(id: "job-1")
        let sample = await samples.save()

        // then
        #expect(detail == .sessionExpired)
        #expect(revised == .sessionExpired)
        #expect(trashed == .sessionExpired)
        #expect(restored == .sessionExpired)
        #expect(page == .sessionExpired)
        #expect(emptied == .sessionExpired)
        #expect(started == .sessionExpired)
        #expect(status == .sessionExpired)
        #expect(sample == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }
}
