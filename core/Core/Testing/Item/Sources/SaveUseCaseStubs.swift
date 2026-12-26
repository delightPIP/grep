import CommonTesting
import ItemDomain

// 저장 UseCase 대역. 화면 테스트와 Example이 쓴다.

/// `SaveItemUseCase`가 받은 값.
public struct SaveItemCall: Equatable, Sendable {
    public let request: SaveRequest
    public let idempotencyKey: String

    public init(request: SaveRequest, idempotencyKey: String) {
        self.request = request
        self.idempotencyKey = idempotencyKey
    }
}

public final class SaveItemUseCaseStub: UseCaseStub<SaveItemCall, SaveOutcome>, SaveItemUseCase {
    public init(outcome: SaveOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome {
        await answer(SaveItemCall(request: request, idempotencyKey: idempotencyKey))
    }
}

/// `CreateUploadUseCase`가 받은 값.
public struct CreateUploadCall: Equatable, Sendable {
    public let fileName: String
    public let size: Int

    public init(fileName: String, size: Int) {
        self.fileName = fileName
        self.size = size
    }
}

public final class CreateUploadUseCaseStub: UseCaseStub<CreateUploadCall, UploadSlotOutcome>, CreateUploadUseCase {
    public init(outcome: UploadSlotOutcome? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(fileName: String, size: Int) async -> UploadSlotOutcome {
        await answer(CreateUploadCall(fileName: fileName, size: size))
    }
}

/// 놓은 파일마다 답할 때와 내용을 테스트가 정한다. 실제와 같이 만료·취소되면 남은 파일을 저장하지 않는다.
@MainActor
public final class SaveDroppedFilesUseCaseStub: SaveDroppedFilesUseCase {
    /// 파일 하나의 저장. `each.respond(_:)`로 답하면 다음 파일로 넘어간다.
    public final class Each: UseCaseStub<DroppedFile, SaveOutcome> {}

    public let each: Each
    /// 받은 파일 묶음, 차례대로.
    public private(set) var received: [[DroppedFile]] = []

    public init(outcome: SaveOutcome? = nil) {
        each = Each(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(
        _ files: [DroppedFile], each onSaved: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        received.append(files)
        var tally = SaveTally()
        for (index, file) in files.enumerated() {
            let outcome = await each.answer(file)
            if case .sessionExpired = outcome { return .sessionExpired }
            guard onSaved(index, outcome), !Task.isCancelled else { return .cancelled }
            tally.add(outcome, fileName: file.name)
        }
        return .finished(tally)
    }
}

/// 놓은 파일 이름표를 모은다.
@MainActor
public final class ReleaseDroppedFilesUseCaseSpy: ReleaseDroppedFilesUseCase {
    public private(set) var releasedIDs: [String] = []

    public init() {}

    public func execute(_ files: [DroppedFile]) { releasedIDs += files.map(\.id) }
}
