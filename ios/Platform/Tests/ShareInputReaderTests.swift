import Foundation
@testable import GrepPlatform
import Testing
import UniformTypeIdentifiers

/// 공유 시트가 넘긴 첨부 읽기(#216). 파일은 COM-004의 8종만 받고, 읽지 못한 첨부가 있으면 알린다(MOB-003 규칙 10).
@MainActor
struct ShareInputReaderTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-reader-\(UUID().uuidString)", isDirectory: true)
    private var staging: URL { folder.appendingPathComponent("Incoming", isDirectory: true) }

    /// 파일 앱이 공유하는 것처럼 디스크의 파일로 첨부를 만든다.
    private func fileProvider(_ name: String) throws -> NSItemProvider {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try Data("내용".utf8).write(to: url)
        return try #require(NSItemProvider(contentsOf: url))
    }

    private func read(_ providers: [NSItemProvider]) async -> ShareReadResult {
        let item = NSExtensionItem()
        item.attachments = providers
        return await ShareInputReader.read([item], staging: staging)
    }

    private func fileNames(_ result: ShareReadResult) -> [String] {
        result.inputs.compactMap { input in
            if case .file(_, let name) = input { return name }
            return nil
        }
    }

    @Test(arguments: ["a.png", "a.jpg", "a.webp", "a.heic", "a.pdf", "회의록.docx", "회의록.md", "회의록.txt"])
    func 받는형식의파일일때_첨부를읽으면_이름을살려파일로받는지(name: String) async throws {
        // given
        let provider = try fileProvider(name)

        // when
        let result = await read([provider])

        // then: COM-004 값 표의 8종
        #expect(fileNames(result) == [name])
        #expect(!result.hasUnreadable)
    }

    @Test(arguments: ["a.zip", "a.gif", "a.mov", "a.html"])
    func 받지않는형식이섞였을때_첨부를읽으면_나머지만받고읽지못한것이있다고알리는지(name: String) async throws {
        // given
        let providers = [try fileProvider("a.png"), try fileProvider(name)]

        // when
        let result = await read(providers)

        // then
        #expect(fileNames(result) == ["a.png"])
        #expect(result.hasUnreadable)
    }

    @Test func 형식을밝히지않은이미지일때_첨부를읽으면_파일로받아서버판정에맡기는지() async {
        // given: 화면 캡처 편집처럼 `public.image`만 알리는 앱이 있다
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.image.identifier, visibility: .all) { completion in
            completion(Data([0x89, 0x50]), nil)
            return nil
        }

        // when
        let result = await read([provider])

        // then
        #expect(result.inputs.map(\.kindWord) == ["이미지"])
        #expect(!result.hasUnreadable)
    }

    @Test func 웹주소와글을공유할때_첨부를읽으면_링크와글로나누는지() async throws {
        // given
        let link = try #require(URL(string: "https://example.com/a"))
        let providers = [NSItemProvider(object: link as NSURL), NSItemProvider(object: "메모" as NSString)]

        // when
        let result = await read(providers)

        // then
        #expect(result == ShareReadResult(inputs: [.link(link), .text("메모")], hasUnreadable: false))
    }

    @Test func 빈글이딸려왔을때_첨부를읽으면_저장할것이없어읽지못한것으로세지않는지() async throws {
        // given
        let providers = [try fileProvider("a.pdf"), NSItemProvider(object: " \n" as NSString)]

        // when
        let result = await read(providers)

        // then
        #expect(fileNames(result) == ["a.pdf"])
        #expect(!result.hasUnreadable)
    }

    @Test(arguments: [
        ("회의 v1.2", "org.openxmlformats.wordprocessingml.document", "회의 v1.2.docx"),
        ("회의 v1.2", "net.daringfireball.markdown", "회의 v1.2.md"),
        ("IMG_1.HEIC", "public.heic", "IMG_1.HEIC"),
        (nil, "com.adobe.pdf", "document.pdf"),
        (nil, "public.jpeg", "image.jpeg"),
    ] as [(String?, String, String)])
    func 이름에아는확장자가없을때_파일이름을정하면_형식의확장자를붙이는지(suggested: String?, type: String, expected: String) throws {
        // given
        let contentType = try #require(UTType(type))

        // when
        let name = ShareInputReader.fileName(suggested, type: contentType)

        // then
        #expect(name == expected)
    }

    @Test(arguments: [
        ("a.pdf", "PDF"), ("a.png", "이미지"), ("a.HEIC", "이미지"), ("a.docx", "파일"), ("a.md", "파일"), ("a.txt", "파일"),
    ])
    func 받은파일일때_종류낱말을보면_이미지와PDF와파일로나누는지(name: String, word: String) {
        // given
        let input = ShareInput.file(URL(fileURLWithPath: "/tmp/x"), fileName: name)

        // when / then: 여러 건 결과의 종류별 건수(MOB-003 규칙 5)
        #expect(input.kindWord == word)
    }
}
