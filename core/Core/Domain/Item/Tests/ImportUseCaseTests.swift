import CommonDomain
import ItemDomain
import ItemTesting
import Testing

/// 북마크 가져오기와 샘플 저장 UseCase(user-flow 10절 #127, ARC-010).
@MainActor
struct ImportUseCaseTests {
    private static let running = ImportStatus(
        id: "job-1", isFinished: false, total: 3, done: 0, saved: 0, skipped: 0, failed: 0, overLimit: 0, failedUrls: []
    )
    private static let files = [
        DroppedFile(id: "f1", name: "bookmarks.html", size: 10), DroppedFile(id: "f2", name: "b.pdf", size: 20),
    ]

    private let repository = FakeImportRepository(startOutcome: .status(ImportUseCaseTests.running))
    private let store = FakeDroppedFileStore()
    private var sut: StartImportUseCaseImpl { StartImportUseCaseImpl(repository: repository, files: store) }

    @Test func 파일을여럿놓았을때_가져오기를시작하면_첫파일글만보내고모두놓는지() async {
        // given
        store.texts = ["f1": "<A>", "f2": "<B>"]
        let sut = sut

        // when
        let outcome = await sut.execute(files: Self.files)

        // then
        #expect(outcome == .status(Self.running))
        #expect(repository.startedHTML == ["<A>"])
        #expect(store.released == ["f1", "f2"])
    }

    @Test func 파일을읽지못할때_가져오기를시작하면_보내지않고놓은뒤서버오류인지() async {
        // given
        let sut = sut

        // when
        let outcome = await sut.execute(files: Self.files)

        // then
        #expect(outcome == .failed(.serverError))
        #expect(repository.startedHTML.isEmpty)
        #expect(store.released == ["f1", "f2"])
    }

    @Test(arguments: [["f1": "<A>"], [:]])
    func 파일을읽는사이취소됐을때_가져오기를시작하면_보내지않고놓은뒤취소인지(texts: [String: String]) async {
        // given: 화면을 떼서 읽기가 취소되면 실패로 알리지 않는다
        store.texts = texts
        store.onRead = { withUnsafeCurrentTask { $0?.cancel() } }
        let sut = sut

        // when
        let outcome = await Task { @MainActor in await sut.execute(files: Self.files) }.value

        // then
        #expect(outcome == .cancelled)
        #expect(repository.startedHTML.isEmpty)
        #expect(store.released == ["f1", "f2"])
    }

    @Test func 놓은파일이없을때_가져오기를시작하면_아무것도보내지않고취소인지() async {
        // given
        let sut = sut

        // when
        let outcome = await sut.execute(files: [])

        // then
        #expect(outcome == .cancelled)
        #expect(repository.startedHTML.isEmpty)
    }

    @Test func 가져오는중일때_진행을받으면_그번호로묻는지() async {
        // given
        repository.statusOutcomes = [.status(Self.running)]
        let sut = FetchImportStatusUseCaseImpl(repository: repository)

        // when
        let outcome = await sut.execute(id: "job-1")

        // then
        #expect(outcome == .status(Self.running))
        #expect(repository.askedIDs == ["job-1"])
    }

    @Test func 샘플을저장하면_저장한번호를돌려주는지() async {
        // given
        let samples = FakeSampleRepository(saveOutcome: .saved(firstNumber: 1, lastNumber: 8, created: true))

        // when
        let outcome = await SaveSamplesUseCaseImpl(repository: samples).execute()

        // then
        #expect(outcome == .saved(firstNumber: 1, lastNumber: 8, created: true))
        #expect(samples.saveCount == 1)
    }
}
