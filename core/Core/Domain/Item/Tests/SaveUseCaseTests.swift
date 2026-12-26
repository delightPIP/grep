import ItemDomain
import ItemTesting
import Testing

/// 저장 UseCase(ARC-005, COM-004).
@MainActor
struct SaveUseCaseTests {
    private static let files = [
        DroppedFile(id: "f1", name: "a.pdf", size: 10), DroppedFile(id: "f2", name: "b.pdf", size: 20),
    ]

    private let repository = FakeSaveRepository(saveOutcome: .failed(.serverError))
    private let store = FakeDroppedFileStore()

    @Test func 저장할것이있을때_저장하면_멱등성키와함께저장소에넘기는지() async {
        // given
        let sut = SaveItemUseCaseImpl(repository: repository)

        // when
        let outcome = await sut.execute(.text("글"), idempotencyKey: "key-1")

        // then
        #expect(outcome == .failed(.serverError))
        #expect(repository.saved == [.init(request: .text("글"), idempotencyKey: "key-1")])
    }

    @Test func 저장할때마다_키를받으면_만드는곳에서새키를꺼내는지() {
        // given
        let keys = FakeSaveKeySource()
        let sut = IssueSaveKeyUseCaseImpl(keys: keys)

        // when
        let received = [sut.execute(), sut.execute()]

        // then
        #expect(received == keys.issued)
        #expect(Set(received).count == 2)
    }

    @Test func 올릴파일이있을때_업로드자리를받으면_이름과크기를넘기는지() async {
        // given
        repository.uploadOutcome = .created(uploadID: "up-1", uploadURL: "https://storage/up-1")
        let sut = CreateUploadUseCaseImpl(repository: repository)

        // when
        let outcome = await sut.execute(fileName: "a.pdf", size: 10)

        // then
        #expect(outcome == .created(uploadID: "up-1", uploadURL: "https://storage/up-1"))
        #expect(repository.uploads.map(\.fileName) == ["a.pdf"])
        #expect(repository.uploads.map(\.size) == [10])
    }

    @Test func 여러건일때_저장하면_건마다결과를알리고합친결과를돌려주는지() async {
        // given
        repository.batchOutcomes = [.failed(.timedOut), .failed(.serverError)]
        let sut = SaveItemsUseCaseImpl(repository: repository)
        var seen: [SaveOutcome] = []

        // when
        let outcome = await sut.execute([.save(.text("가")), .save(.text("나"))]) { _, outcome in
            seen.append(outcome)
            return true
        }

        // then
        #expect(seen == [.failed(.timedOut), .failed(.serverError)])
        #expect(outcome == .finished(SaveTally(failures: [.timedOut, .serverError])))
    }

    @Test func 끌어다놓은파일이있을때_저장하면_파일바이트를받은자리에올리는지() async {
        // given
        let sut = SaveDroppedFilesUseCaseImpl(repository: repository, files: store)

        // when
        let outcome = await sut.execute(Self.files) { _, _ in true }

        // then
        #expect(repository.batchNames == [["a.pdf", "b.pdf"]])
        #expect(store.uploads.map(\.fileID) == ["f1", "f2"])
        #expect(store.uploads.map(\.uploadURL) == ["https://storage/a.pdf", "https://storage/b.pdf"])
        #expect(outcome == .finished(SaveTally(
            failures: [.serverError, .serverError], failedFileNames: ["a.pdf", "b.pdf"]
        )))
    }

    @Test func 파일을올리지못할때_저장하면_그이유를그파일의결과로알리는지() async {
        // given
        store.uploadResult = .failed(.timedOut)
        let sut = SaveDroppedFilesUseCaseImpl(repository: repository, files: store)
        var seen: [SaveOutcome] = []

        // when
        _ = await sut.execute(Self.files) { _, outcome in
            seen.append(outcome)
            return true
        }

        // then
        #expect(seen == [.failed(.timedOut), .failed(.timedOut)])
    }

    @Test func 다쓴파일이있을때_놓으면_모두놓으라고알리는지() {
        // given
        let sut = ReleaseDroppedFilesUseCaseImpl(files: store)

        // when
        sut.execute(Self.files)

        // then
        #expect(store.released == ["f1", "f2"])
    }
}
