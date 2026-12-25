import FeatureDesktop
import Foundation
import GrepMacPlatform
import GrepPlatform
import ItemData
import NetworkInfrastructure
import Testing

@MainActor
struct MacDropSaverTests {
    private static func item(_ number: Int) -> String {
        #"{"number":\#(number),"kind":"link","title":"t","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}"#
    }

    private static func saved(_ result: String, number: Int = 1) -> HTTPResponse {
        response(200, #"{"result":"\#(result)","item":\#(item(number))}"#)
    }

    private static func response(_ status: Int, _ body: String) -> HTTPResponse {
        HTTPResponse(status: status, body: Array(body.utf8))
    }

    private func makeSaver(_ transport: QueuedTransport, token: String? = "token") -> MacDropSaver {
        MacDropSaver(
            saveRepository: SaveRepositoryImpl(httpTransport: transport), accessToken: { token }, uploader: AcceptingUploader()
        )
    }

    private func temporaryFile(named name: String, bytes: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
        try Data(count: bytes).write(to: url)
        return url
    }

    @Test func 로그인전일때_놓으면_dropUnavailable인지() async {
        // given
        let transport = QueuedTransport(responses: [])

        // when
        let result = await makeSaver(transport, token: nil).save([.link("https://example.com/a")])

        // then
        #expect(result == nil)
        #expect(transport.requests.isEmpty)
    }

    @Test func 링크두개를놓았을때_하나가이미있으면_already와번호가담기는지() async {
        // given
        let transport = QueuedTransport(responses: [Self.saved("saved"), Self.saved("duplicate", number: 7)])

        // when
        let result = await makeSaver(transport).save([.link("https://example.com/a"), .link("https://example.com/b")])

        // then
        #expect(result == MoleDropResult(saved: 1, already: 1, inTrash: 0, alreadyNumbers: [7], failures: []))
    }

    @Test func 섞어놓았을때_하나가실패하면_나머지는저장되고합쳐지는지() async throws {
        // given
        let file = try temporaryFile(named: "큰파일.mov", bytes: 10)
        let transport = QueuedTransport(responses: [
            Self.response(413, #"{"code":"too_large","fileName":"큰파일.mov","bytes":30000000}"#),
            Self.saved("saved"),
            Self.saved("inTrash"),
        ])

        // when
        let result = await makeSaver(transport).save([.file(file), .link("https://example.com/a"), .text("메모")])

        // then
        #expect(result == MoleDropResult(
            saved: 1, already: 0, inTrash: 1, alreadyNumbers: [], inTrashNumbers: [1],
            failures: [.tooLarge(fileName: "큰파일.mov", bytes: 30_000_000)],
            failedFileNames: [file.lastPathComponent]
        ))
        #expect(transport.requests.map(\.path) == ["/uploads", "/items", "/items"])
    }

    @Test func 파일을놓았을때_업로드자리에올린뒤저장하는지() async throws {
        // given
        let file = try temporaryFile(named: "캡처.png", bytes: 10)
        let transport = QueuedTransport(responses: [
            Self.response(200, #"{"uploadId":"up-1","uploadUrl":"https://upload.example/up-1"}"#),
            Self.saved("saved"),
        ])

        // when
        let result = await makeSaver(transport).save([.file(file)])

        // then
        #expect(result?.saved == 1)
        #expect(transport.requests.first?.body?.contains("10") == true)
        #expect(transport.requests.last?.body?.contains("up-1") == true)
    }

    @Test func 세션이끝났을때_놓으면_nil인지() async {
        // given
        let transport = QueuedTransport(responses: [Self.response(401, #"{"code":"session_expired"}"#)])

        // when
        let result = await makeSaver(transport).save([.link("https://example.com/a")])

        // then
        #expect(result == nil)
    }

    @Test func 글이링크하나일때_링크로저장하는지() async {
        // given
        let transport = QueuedTransport(responses: [Self.saved("saved")])

        // when
        _ = await makeSaver(transport).save([.text("  https://example.com/a \n")])

        // then
        #expect(transport.requests.first?.body?.contains(#""kind":"link""#) == true)
    }

    @Test func 폴더와링크를놓았을때_링크는저장되고폴더는읽지못함으로남는지() async throws {
        // given
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("폴더-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let transport = QueuedTransport(responses: [Self.saved("saved")])

        // when
        let result = await makeSaver(transport).save([.file(folder), .link("https://example.com/a")])

        // then
        #expect(result == MoleDropResult(saved: 1, failures: [.unreadable], failedFileNames: [folder.lastPathComponent]))
        #expect(transport.requests.map(\.path) == ["/items"])
    }

    @Test func 크기를못읽는파일을놓았을때_업로드하지않고읽지못함인지() async {
        // given
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-없는파일.pdf")
        let transport = QueuedTransport(responses: [])

        // when
        let result = await makeSaver(transport).save([.file(missing)])

        // then
        #expect(result == MoleDropResult(failures: [.unreadable], failedFileNames: [missing.lastPathComponent]))
        #expect(transport.requests.isEmpty)
    }

    @Test func 읽기에실패한항목만놓았을때_로그인전이어도읽지못함결과인지() async {
        // given
        let transport = QueuedTransport(responses: [])

        // when
        let result = await makeSaver(transport, token: nil).save([.unreadable(name: "메모.rtf")])

        // then
        #expect(result == MoleDropResult(failures: [.unreadable], failedFileNames: ["메모.rtf"]))
    }

    @Test func 링크와읽기실패를섞어놓았을때_성공만이아니라실패줄도담기는지() async {
        // given
        let transport = QueuedTransport(responses: [Self.saved("saved")])

        // when
        let result = await makeSaver(transport).save([.link("https://example.com/a"), .unreadable(name: "")])

        // then
        #expect(result?.saved == 1)
        #expect(result?.failures == [.unreadable])
    }
}

@MainActor
private final class QueuedTransport: HTTPTransport {
    private var responses: [HTTPResponse]
    private(set) var requests: [HTTPRequest] = []

    init(responses: [HTTPResponse]) {
        self.responses = responses
    }

    func send(_ request: HTTPRequest) async throws(HTTPTransportError) -> HTTPResponse {
        requests.append(request)
        guard !responses.isEmpty else { throw .unreachable }
        return responses.removeFirst()
    }
}

@MainActor
private final class AcceptingUploader: ShareFileUploading {
    func upload(fileAt url: URL, to uploadURL: String) async -> Bool { true }
}
