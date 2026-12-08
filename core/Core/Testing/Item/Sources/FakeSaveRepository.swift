import GrepDomain
import ItemDomain

/// `SaveRepository` 대역. 한 건 저장은 정해 둔 결과를 돌려주고, 여러 건은 건마다 정해 둔 결과를 [each]에 넘긴다.
@MainActor
public final class FakeSaveRepository: SaveRepository {
    public struct Saved: Equatable {
        public let request: SaveRequest
        public let idempotencyKey: String
    }

    public var saveOutcome: SaveOutcome
    public var uploadOutcome: UploadSlotOutcome = .cancelled
    /// 여러 건 저장에서 건마다 돌려줄 결과. 모자라면 `saveOutcome`을 쓴다.
    public var batchOutcomes: [SaveOutcome]
    public private(set) var saved: [Saved] = []
    public private(set) var batchSizes: [Int] = []
    /// 업로드 자리를 받은 (파일 이름, 크기).
    public private(set) var uploads: [(fileName: String, size: Int)] = []

    public init(saveOutcome: SaveOutcome = .cancelled, batchOutcomes: [SaveOutcome] = []) {
        self.saveOutcome = saveOutcome
        self.batchOutcomes = batchOutcomes
    }

    public func save(_ request: SaveRequest, idempotencyKey: String, accessToken: String) async -> SaveOutcome {
        saved.append(Saved(request: request, idempotencyKey: idempotencyKey))
        return saveOutcome
    }

    public func createUpload(fileName: String, size: Int, accessToken: String) async -> UploadSlotOutcome {
        uploads.append((fileName, size))
        return uploadOutcome
    }

    public func save(
        _ items: [SaveBatchItem],
        accessToken: String,
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        batchSizes.append(items.count)
        var tally = SaveTally()
        for index in items.indices {
            let outcome = index < batchOutcomes.count ? batchOutcomes[index] : saveOutcome
            if case .sessionExpired = outcome { return .sessionExpired }
            guard each(index, outcome) else { return .cancelled }
            tally.add(outcome)
        }
        return .finished(tally)
    }
}
