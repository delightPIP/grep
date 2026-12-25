import AuthTesting
import FileTesting
import Foundation
import ItemData
import ItemDomain
import NetworkTesting
import Testing
import TimeTesting
@testable import GrepAndroid

@MainActor
struct ShareSaverTests {
    private let item = #"{"number":7,"kind":"link","title":"결제 가이드","source":"a.com","status":"received","blockedReason":null,"#
        + #""listSummary":null,"summarySource":null,"partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00"}"#

    private func saver(token: String? = "tok", files: FakeFilePort = FakeFilePort())
        -> (ShareSaver, FakeHTTPTransport, FakeFilePort) {
        let transport = FakeHTTPTransport()
        let saver = ShareSaver(authService: FakeAuthService(token: token), saveRepository: SaveRepositoryImpl(httpTransport: transport), files: files)
        return (saver, transport, files)
    }

    @Test
    func 로그인하지않았을때_공유로받은링크를저장하면_서버를부르지않고로그인안내인지() async {
        // given
        let (saver, transport, _) = saver(token: nil)

        // when
        let outcome = await saver.save(.link("https://a.com"), idempotencyKey: UUID())

        // then
        #expect(outcome == .notSignedIn)
        #expect(transport.requests.isEmpty)
    }

    @Test
    func 링크를저장할때_서버가저장하면_같은멱등키로보내고저장결과JSON을만드는지() async throws {
        // given
        let (saver, transport, _) = saver()
        let key = try #require(UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF"))
        var outcome: ShareSaveOutcome?
        Task { outcome = await saver.save(.link("https://a.com"), idempotencyKey: key) }
        await runCurrent()

        // when
        transport.respond(status: 201, json: #"{"result":"saved","item":\#(item)}"#)
        await runCurrent()

        // then
        let request = try #require(transport.requests.first)
        #expect(request.headers["Idempotency-Key"] == "6f9619ff-8b86-d011-b42d-00c04fc964ff")
        let json = ShareSaveEncoder.encode(try #require(outcome))
        #expect(json == #"{"kind":"link","number":7,"result":"saved","status":"received","title":"결제 가이드"}"#)
    }

    @Test
    func 연결이끊겼을때_저장하면_다시시도할결과인지() async {
        // given
        let (saver, transport, _) = saver()
        var outcome: ShareSaveOutcome?
        Task { outcome = await saver.save(.text("메모"), idempotencyKey: UUID()) }
        await runCurrent()

        // when
        transport.respond(.failure(.unreachable))
        await runCurrent()

        // then
        #expect(outcome == .retryable(.disconnected))
        #expect(ShareSaveEncoder.encode(.retryable(.disconnected)) == #"{"reason":"disconnected","result":"retry"}"#)
    }

    @Test
    func 파일을저장할때_업로드자리를받으면_등록한파일을올리고파일로저장하는지() async throws {
        // given
        let (saver, transport, files) = saver()
        var outcome: ShareSaveOutcome?
        Task { outcome = await saver.save(.file(id: "share-1", name: "a.pdf", size: 1024), idempotencyKey: UUID()) }
        await runCurrent()

        // when
        transport.respond(status: 201, json: #"{"uploadId":"up-1","uploadUrl":"https://s/u"}"#)
        await runCurrent()
        transport.respond(status: 201, json: #"{"result":"saved","item":\#(item)}"#)
        await runCurrent()

        // then
        #expect(files.uploads.map(\.fileID) == ["share-1"])
        #expect(files.uploads.map(\.uploadURL) == ["https://s/u"])
        if case .saved(let saved) = try #require(outcome) {
            #expect(saved.number == 7)
        } else {
            Issue.record("저장 결과가 아님: \(String(describing: outcome))")
        }
    }

    @Test
    func 실패종류마다_결과를나누면_망문제는다시시도이고형식크기는멈추는지() {
        // given & when & then
        #expect(ShareSaver.outcome(of: SaveFailure.timedOut) == .retryable(.timedOut))
        #expect(ShareSaver.outcome(of: SaveFailure.serverError) == .retryable(.serverError))
        #expect(ShareSaver.outcome(of: SaveFailure.unsupportedFormat(fileExtension: "exe")) == .failed(.unsupportedFormat(fileExtension: "exe")))
        #expect(ShareSaveEncoder.encode(.failed(.tooLarge(fileName: "a", bytes: 1))) == #"{"bytes":1,"fileName":"a","reason":"tooLarge","result":"failed"}"#)
        #expect(ShareSaveEncoder.encode(.failed(.unsupportedFormat(fileExtension: "zip"))) == #"{"fileExtension":"zip","reason":"unsupportedFormat","result":"failed"}"#)
    }
}
