import CommonTesting
import ItemDomain

// 가져오기·샘플 저장 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class StartImportUseCaseStub: UseCaseStub<[DroppedFile], ImportOutcome>, StartImportUseCase {
    public init(outcome: ImportOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(files: [DroppedFile]) async -> ImportOutcome {
        await answer(files)
    }
}

public final class FetchImportStatusUseCaseStub: UseCaseStub<String, ImportOutcome>, FetchImportStatusUseCase {
    public init(outcome: ImportOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(id: String) async -> ImportOutcome {
        await answer(id)
    }
}

public final class SaveSamplesUseCaseStub: UseCaseStub<Void, SampleSaveOutcome>, SaveSamplesUseCase {
    public init(outcome: SampleSaveOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> SampleSaveOutcome {
        await answer(())
    }
}
