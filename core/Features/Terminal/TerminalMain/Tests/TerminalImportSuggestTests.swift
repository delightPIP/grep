import FeatureTerminalInterface
import ItemDomain
import Testing

@testable import FeatureTerminal

/// #172 끌어다 놓은 북마크 파일(`html`·`htm`)이 받지 않는 형식이면 `가져오기`를 제안한다.
@MainActor
struct TerminalImportSuggestTests {
    private typealias Fixture = TerminalFixture

    private static let file = DroppedFile(id: "file-1", name: "bookmarks.html", size: 120)

    private static func unsupported(_ fileExtension: String) -> SaveOutcome {
        .failed(.unsupportedFormat(fileExtension: fileExtension))
    }

    /// 북마크 파일을 놓고 서버가 받지 않는 형식이라고 답하게 한다.
    private func dropRejected(
        _ fixture: Fixture, file: DroppedFile = TerminalImportSuggestTests.file, fileExtension: String = "html"
    ) async {
        await fixture.send(.filesDropped(files: [file]))
        await fixture.respond(\.saveDroppedFiles.each, Self.unsupported(fileExtension))
    }

    @Test(arguments: ["html", "htm", "HTML"])
    func 북마크파일을놓았을때_받지않는형식이면_가져오기를제안하고파일을놓지않는지(fileExtension: String) async {
        // given
        let fixture = Fixture()
        await fixture.attach()

        // when
        await dropRejected(fixture, fileExtension: fileExtension)

        // then
        #expect(fixture.state.lines.suffix(2) == [
            .saveFailed(reason: .unsupportedFormat(fileExtension: fileExtension), recovery: .file(name: "bookmarks.html")),
            .importSuggest(fileName: "bookmarks.html"),
        ])
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs.isEmpty)
    }

    @Test func 다른파일을놓았을때_받지않는형식이면_제안하지않고파일을놓는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        let zip = DroppedFile(id: "z", name: "자료.zip", size: 10)

        // when
        await dropRejected(fixture, file: zip, fileExtension: "zip")

        // then
        #expect(fixture.state.lines.last == .saveFailed(reason: .unsupportedFormat(fileExtension: "zip"), recovery: .file(name: "자료.zip")))
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs == ["z"])
    }

    @Test(arguments: ["가져오기", "bring"])
    func 가져오기를제안했을때_가져오기를치면_파일을다시받지않고그파일로가져오는지(command: String) async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await dropRejected(fixture)

        // when
        await fixture.submit(command)

        // then
        #expect(fixture.stubs.startImport.received == [[Self.file]])
        #expect(fixture.state.lines.last == .prompt(text: command))
        // 다 쓴 파일은 가져오기가 놓는다. 화면이 먼저 놓으면 내용을 읽지 못한다.
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs.isEmpty)
    }

    @Test func 제안한파일을보냈을때_서버가진행을답하면_진행줄을찍는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await dropRejected(fixture)
        await fixture.submit("가져오기")

        // when
        await fixture.respond(\.startImport, .status(ImportStatus(
            id: "job-1", isFinished: false, total: 3, done: 0, saved: 0, skipped: 0, failed: 0, overLimit: 0, failedUrls: []
        )))

        // then
        #expect(fixture.state.lines.last == .importProgress(done: 0, total: 3))
    }

    @Test func 가져오기를제안했을때_다른명령을치면_파일을놓고기억을지우는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await dropRejected(fixture)

        // when
        await fixture.submit("도움말")
        await fixture.submit("가져오기")

        // then
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs == [Self.file.id])
        #expect(fixture.state.lines.suffix(2) == [.prompt(text: "가져오기"), .importPrompt])
        #expect(fixture.stubs.startImport.received.isEmpty)
    }

    @Test func 가져오기를제안했을때_다른파일을놓으면_앞파일을놓고새파일은저장하는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await dropRejected(fixture)
        let pdf = DroppedFile(id: "p", name: "예산안.pdf", size: 10)

        // when
        await fixture.send(.filesDropped(files: [pdf]))

        // then
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs == [Self.file.id])
        #expect(fixture.state.lines.last == .prompt(text: "담기 예산안.pdf"))
        #expect(fixture.stubs.saveDroppedFiles.received.last == [pdf])
    }

    @Test func 가져오기를제안했을때_글을붙여넣으면_파일을놓고기억을지우는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        await dropRejected(fixture)

        // when
        await fixture.send(.pasted(text: "메모"))

        // then
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs == [Self.file.id])
    }

    @Test func 북마크파일둘을놓았을때_둘다받지않는형식이면_나중파일만기억하는지() async {
        // given
        let fixture = Fixture()
        await fixture.attach()
        let second = DroppedFile(id: "file-2", name: "old.htm", size: 80)
        await fixture.send(.filesDropped(files: [Self.file, second]))

        // when
        await fixture.respond(\.saveDroppedFiles.each, Self.unsupported("html"))
        await fixture.respond(\.saveDroppedFiles.each, Self.unsupported("htm"))

        // then
        #expect(fixture.state.lines.suffix(4) == [
            .saveFailed(reason: .unsupportedFormat(fileExtension: "html"), recovery: .file(name: "bookmarks.html")),
            .importSuggest(fileName: "bookmarks.html"),
            .saveFailed(reason: .unsupportedFormat(fileExtension: "htm"), recovery: .file(name: "old.htm")),
            .importSuggest(fileName: "old.htm"),
        ])
        #expect(fixture.stubs.releaseDroppedFiles.releasedIDs == [Self.file.id])
    }
}
