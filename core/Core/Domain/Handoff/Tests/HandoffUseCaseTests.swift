import HandoffDomain
import HandoffTesting
import Testing

/// 넘기기 UseCase(COM-008, ARC-003, #105).
@MainActor
struct HandoffUseCaseTests {
    private let repository = FakeHandoffRepository(composeOutcome: .bundleNotFound)
    private let clipboard = FakeHandoffClipboard()

    @Test func 번호나묶음을줄때_넘길글을받으면_각각그것으로묻는지() async {
        // given
        let repository = repository

        // when
        let byNumbers = await ComposeHandoffUseCaseImpl(repository: repository).execute(numbers: [3, 1])
        let byBundle = await ComposeBundleHandoffUseCaseImpl(repository: repository).execute(bundle: "결제")

        // then
        #expect(byNumbers == .bundleNotFound)
        #expect(byBundle == .bundleNotFound)
        #expect(repository.composedNumbers == [[3, 1]])
        #expect(repository.composedBundles == ["결제"])
    }

    @Test(arguments: [true, false])
    func 넘길글이있을때_복사하면_넣었는지를돌려주는지(isAllowed: Bool) async {
        // given
        clipboard.isAllowed = isAllowed
        let sut = CopyHandoffTextUseCaseImpl(clipboard: clipboard)

        // when
        let isCopied = await sut.execute("넘길 글")

        // then
        #expect(isCopied == isAllowed)
        #expect(clipboard.copied == ["넘길 글"])
    }

    @Test func 복사했을때_알리면_번호와방법을넘기는지() async {
        // given
        let sut = ReportHandoffCopiedUseCaseImpl(repository: repository)

        // when
        await sut.execute(numbers: [3, 1], method: .pipe)

        // then
        #expect(repository.reports.map(\.numbers) == [[3, 1]])
        #expect(repository.reports.map(\.method) == [.pipe])
    }
}
