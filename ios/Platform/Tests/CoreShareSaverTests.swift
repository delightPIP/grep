import Foundation
import GrepCoreTesting
import ItemData
import NetworkInfrastructure
import Testing
@testable import GrepPlatform

/// 대기열 한 칸을 core `SaveRepository`로 저장하는 `CoreShareSaver`(#204). 같은 링크 판정은 서버가 한다(COM-001).
@MainActor
struct CoreShareSaverTests {
    private let item = #"{"number":1,"kind":"link","title":"t","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}"#

    private func response(_ status: Int, _ body: String) -> HTTPResponse {
        HTTPResponse(status: status, body: Array(body.utf8))
    }

    private func makeSaver(
        transport: TransportStub,
        token: String? = "token",
        uploader: UploaderStub = UploaderStub()
    ) -> CoreShareSaver {
        CoreShareSaver(
            saveRepository: SaveRepositoryImpl(httpTransport: transport),
            accessToken: { token },
            fileDirectory: FileManager.default.temporaryDirectory,
            uploader: uploader
        )
    }

    @Test(arguments: ["saved", "duplicate", "inTrash"])
    func 서버가저장했거나이미있다고답할때_저장하면_대기열에서빼는지(result: String) async {
        // given
        let transport = TransportStub(responses: [response(200, #"{"result":"\#(result)","item":\#(item)}"#)])
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"))

        // when
        let outcome = await makeSaver(transport: transport).save(entry)

        // then
        #expect(outcome == .done)
        #expect(transport.requests.first?.path == "/items")
        #expect(transport.requests.first?.headers["Idempotency-Key"] == entry.idempotencyKey.uuidString.lowercased())
    }

    @Test func 서버가세션만료로답할때_저장하면_세션만료로멈추는지() async {
        // given
        let transport = TransportStub(responses: [response(401, #"{"code":"session_expired"}"#)])

        // when
        let outcome = await makeSaver(transport: transport).save(ShareQueueEntry(payload: .text("글")))

        // then
        #expect(outcome == .sessionExpired)
    }

    @Test func 토큰이없을때_저장하면_요청없이세션만료인지() async {
        // given
        let transport = TransportStub(responses: [])

        // when
        let outcome = await makeSaver(transport: transport, token: nil).save(ShareQueueEntry(payload: .text("글")))

        // then
        #expect(outcome == .sessionExpired)
        #expect(transport.requests.isEmpty)
    }

    @Test func 연결이끊겼을때_저장하면_다시시도로남기는지() async {
        // given
        let transport = TransportStub(responses: [], error: .unreachable)

        // when
        let outcome = await makeSaver(transport: transport).save(ShareQueueEntry(payload: .link(url: "https://example.com/a")))

        // then
        #expect(outcome == .retryLater)
    }

    @Test func 파일을받았을때_저장하면_업로드자리를받아올린뒤그자리로저장하는지() async throws {
        // given
        let transport = TransportStub(responses: [
            response(200, #"{"uploadId":"up-1","uploadUrl":"https://upload.example/up-1"}"#),
            response(200, #"{"result":"saved","item":\#(item)}"#),
        ])
        let uploader = UploaderStub()
        let entry = ShareQueueEntry(payload: .file(fileName: "캡처.png", storedFileName: "abc-캡처.png", size: 10))

        // when
        let outcome = await makeSaver(transport: transport, uploader: uploader).save(entry)

        // then
        #expect(outcome == .done)
        #expect(transport.requests.map(\.path) == ["/uploads", "/items"])
        #expect(uploader.uploads.map(\.1) == ["https://upload.example/up-1"])
        #expect(uploader.uploads.first?.0.lastPathComponent == "abc-캡처.png")
        #expect(transport.requests.last?.body?.contains("up-1") == true)
    }

    @Test func 파일올리기가실패할때_저장하면_서버에저장하지않고다시시도로남기는지() async {
        // given
        let transport = TransportStub(responses: [
            response(200, #"{"uploadId":"up-1","uploadUrl":"https://upload.example/up-1"}"#),
        ])
        let uploader = UploaderStub(fails: true)
        let entry = ShareQueueEntry(payload: .file(fileName: "a.pdf", storedFileName: "x-a.pdf", size: 10))

        // when
        let outcome = await makeSaver(transport: transport, uploader: uploader).save(entry)

        // then
        #expect(outcome == .retryLater)
        #expect(transport.requests.map(\.path) == ["/uploads"])
    }
}

@MainActor
struct CoreShareSaverOwnerTests {
    @Test func 다른계정이넣은칸일때_저장하면_보내지않고거절하는지() async {
        // given
        let transport = TransportStub(responses: [])
        let saver = CoreShareSaver(saveRepository: SaveRepositoryImpl(httpTransport: transport), accessToken: { fakeAccessToken(subject: "user-b") }, fileDirectory: FileManager.default.temporaryDirectory, uploader: UploaderStub())
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"), ownerSubject: "user-a")

        // when
        let outcome = await saver.save(entry)

        // then
        #expect(outcome == .rejected)
        #expect(transport.requests.isEmpty)
    }
}

@MainActor
struct CoreShareSaverFailureReasonTests {
    @Test func 연결이끊겼을때_저장하면_칸별로실패이유를기억하는지() async {
        // given
        let transport = TransportStub(responses: [], error: .unreachable)
        let saver = CoreShareSaver(saveRepository: SaveRepositoryImpl(httpTransport: transport), accessToken: { "token" }, fileDirectory: FileManager.default.temporaryDirectory, uploader: UploaderStub())
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"))

        // when
        _ = await saver.save(entry)

        // then
        #expect(saver.failureReason(for: entry.id) == .disconnected)
    }
}

@MainActor
struct CoreShareSaverDetailTests {
    private let item = #"{"number":30,"kind":"link","title":"제목","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}"#

    @Test(arguments: [
        ("saved", ShareSavedItem.saved(number: 30, title: "제목", source: "example.com")),
        ("duplicate", ShareSavedItem.duplicate(number: 30)),
        ("inTrash", ShareSavedItem.inTrash(number: 30)),
    ])
    func 서버가결과를돌려줄때_저장하면_그결과를칸별로기억하는지(result: String, expected: ShareSavedItem) async {
        // given
        let transport = TransportStub(responses: [HTTPResponse(status: 200, body: Array(#"{"result":"\#(result)","item":\#(item)}"#.utf8))])
        let saver = CoreShareSaver(saveRepository: SaveRepositoryImpl(httpTransport: transport), accessToken: { "token" }, fileDirectory: FileManager.default.temporaryDirectory, uploader: UploaderStub())
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"))

        // when
        _ = await saver.save(entry)

        // then
        #expect(saver.detail(for: entry.id) == expected)
    }
}

@MainActor
private final class TransportStub: HTTPTransport {
    private var responses: [HTTPResponse]
    private let error: HTTPTransportError?
    private(set) var requests: [HTTPRequest] = []

    init(responses: [HTTPResponse], error: HTTPTransportError? = nil) {
        self.responses = responses
        self.error = error
    }

    func send(_ request: HTTPRequest) async throws(HTTPTransportError) -> HTTPResponse {
        requests.append(request)
        if let error { throw error }
        guard !responses.isEmpty else { throw .unreachable }
        return responses.removeFirst()
    }
}

@MainActor
private final class UploaderStub: ShareFileUploading {
    private let fails: Bool
    private(set) var uploads: [(URL, String)] = []

    init(fails: Bool = false) {
        self.fails = fails
    }

    func upload(fileAt url: URL, to uploadURL: String) async -> Bool {
        uploads.append((url, uploadURL))
        return !fails
    }
}
