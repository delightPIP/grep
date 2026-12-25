import FeatureDesktop
import Foundation
import GrepMacPlatform
import GrepPlatform
import ItemDomain
import ItemTesting
import Testing

@MainActor
struct MacDropSaverTests {
    private let repository = FakeSaveRepository()
    private let uploader = UploaderSpy()

    private static func item(_ number: Int = 1) -> ItemSummary {
        ItemSummary(
            number: number, kind: .link, title: "t", source: "example.com", status: .ready, tags: [],
            savedAt: "2026-11-26T05:03:00Z"
        )
    }

    /// 건마다 돌려줄 결과를 정한 저장기. 여러 건을 합치는 규칙은 core에 있다.
    private func makeSaver(_ outcomes: [SaveOutcome]) -> MacDropSaver {
        repository.batchOutcomes = outcomes
        return MacDropSaver(saveItems: SaveItemsUseCaseImpl(repository: repository), uploader: uploader)
    }

    private func temporaryFile(named name: String, bytes: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
        try Data(count: bytes).write(to: url)
        return url
    }

    /// core에 넘긴 링크·글 저장 요청.
    private var requests: [SaveRequest] {
        repository.batches.joined().compactMap { if case .save(let request) = $0 { request } else { nil } }
    }

    @Test func 로그인전이거나세션이끝났을때_놓으면_nil인지() async {
        // given
        let saver = makeSaver([.sessionExpired])

        // when
        let result = await saver.save([.link("https://example.com/a")])

        // then
        #expect(result == nil)
    }

    @Test func 링크두개를놓았을때_하나가이미있으면_already와번호가담기는지() async {
        // given
        let saver = makeSaver([.saved(Self.item()), .duplicate(Self.item(7))])

        // when
        let result = await saver.save([.link("https://example.com/a"), .link("https://example.com/b")])

        // then
        #expect(result == MoleDropResult(saved: 1, already: 1, inTrash: 0, alreadyNumbers: [7], failures: []))
    }

    @Test func 섞어놓았을때_하나가실패하면_나머지는저장되고합쳐지는지() async throws {
        // given
        let file = try temporaryFile(named: "큰파일.mov", bytes: 10)
        let saver = makeSaver([
            .failed(.tooLarge(fileName: "큰파일.mov", bytes: 30_000_000)), .saved(Self.item()), .inTrash(Self.item()),
        ])

        // when
        let result = await saver.save([.file(file), .link("https://example.com/a"), .text("메모")])

        // then
        #expect(result == MoleDropResult(
            saved: 1, already: 0, inTrash: 1, alreadyNumbers: [], inTrashNumbers: [1],
            failures: [.tooLarge(fileName: "큰파일.mov", bytes: 30_000_000)],
            failedFileNames: [file.lastPathComponent]
        ))
        #expect(requests == [.link(url: "https://example.com/a"), .text("메모")])
    }

    @Test func 파일을놓았을때_이름과크기를넘기고받은자리에그파일을올리는지() async throws {
        // given
        let file = try temporaryFile(named: "캡처.png", bytes: 10)
        let saver = makeSaver([.saved(Self.item())])

        // when
        let result = await saver.save([.file(file)])

        // then
        let sizes = repository.batches.joined().compactMap { if case .file(_, let size, _) = $0 { size } else { nil } }
        #expect(result?.saved == 1)
        #expect(repository.batchNames == [[file.lastPathComponent]])
        #expect(sizes == [10])
        #expect(uploader.uploads.map(\.0) == [file])
        #expect(uploader.uploads.map(\.1) == ["https://storage/\(file.lastPathComponent)"])
    }

    @Test func 파일을올리지못했을때_놓으면_연결끊김실패로담기는지() async throws {
        // given
        let file = try temporaryFile(named: "캡처.png", bytes: 10)
        uploader.fails = true
        let saver = makeSaver([.saved(Self.item())])

        // when
        let result = await saver.save([.file(file)])

        // then
        #expect(result == MoleDropResult(failures: [.disconnected], failedFileNames: [file.lastPathComponent]))
    }

    @Test func 글이링크하나일때_링크로저장하는지() async {
        // given
        let saver = makeSaver([.saved(Self.item())])

        // when
        _ = await saver.save([.text("  https://example.com/a \n")])

        // then
        #expect(requests == [.link(url: "https://example.com/a")])
    }

    @Test func 폴더와링크를놓았을때_링크는저장되고폴더는읽지못함으로남는지() async throws {
        // given
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("폴더-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let saver = makeSaver([.saved(Self.item())])

        // when
        let result = await saver.save([.file(folder), .link("https://example.com/a")])

        // then
        #expect(result == MoleDropResult(saved: 1, failures: [.unreadable], failedFileNames: [folder.lastPathComponent]))
        #expect(repository.batchSizes == [1])
    }

    @Test func 크기를못읽는파일을놓았을때_업로드하지않고읽지못함인지() async {
        // given
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-없는파일.pdf")

        // when
        let result = await makeSaver([]).save([.file(missing)])

        // then
        #expect(result == MoleDropResult(failures: [.unreadable], failedFileNames: [missing.lastPathComponent]))
        #expect(repository.batches.isEmpty)
    }

    @Test func 읽기에실패한항목만놓았을때_로그인전이어도읽지못함결과인지() async {
        // given
        let saver = makeSaver([.sessionExpired])

        // when
        let result = await saver.save([.unreadable(name: "메모.rtf")])

        // then
        #expect(result == MoleDropResult(failures: [.unreadable], failedFileNames: ["메모.rtf"]))
    }

    @Test func 링크와읽기실패를섞어놓았을때_성공만이아니라실패줄도담기는지() async {
        // given
        let saver = makeSaver([.saved(Self.item())])

        // when
        let result = await saver.save([.link("https://example.com/a"), .unreadable(name: "")])

        // then
        #expect(result?.saved == 1)
        #expect(result?.failures == [.unreadable])
    }
}

@MainActor
private final class UploaderSpy: ShareFileUploading {
    var fails = false
    private(set) var uploads: [(URL, String)] = []

    func upload(fileAt url: URL, to uploadURL: String) async -> Bool {
        uploads.append((url, uploadURL))
        return !fails
    }
}
