import ItemDomain

/// `SaveRepository` 대역. 한 건 저장은 정해 둔 결과를 돌려주고, 여러 건은 건마다 정해 둔 결과를 [each]에 넘긴다.
/// 파일은 `https://storage/<이름>`에 올리게 하고, 올리지 못하면 그 이유가 그 건의 결과다.
@MainActor
public final class FakeSaveRepository: SaveRepository {
    public struct Saved: Equatable {
        public let request: SaveRequest
        public let idempotencyKey: String

        public init(request: SaveRequest, idempotencyKey: String) {
            self.request = request
            self.idempotencyKey = idempotencyKey
        }
    }

    public var saveOutcome: SaveOutcome
    public var uploadOutcome: UploadSlotOutcome = .cancelled
    /// 여러 건 저장에서 건마다 돌려줄 결과. 모자라면 `saveOutcome`을 쓴다.
    public var batchOutcomes: [SaveOutcome]
    public private(set) var saved: [Saved] = []
    /// 여러 건 저장마다 받은 것.
    public private(set) var batches: [[SaveBatchItem]] = []
    public var batchSizes: [Int] { batches.map(\.count) }
    /// 여러 건 저장마다 받은 파일 이름. 링크·글은 빼고 남긴다.
    public var batchNames: [[String]] {
        batches.map { $0.compactMap { if case .file(let name, _, _) = $0 { name } else { nil } } }
    }
    /// 업로드 자리를 받은 (파일 이름, 크기).
    public private(set) var uploads: [(fileName: String, size: Int)] = []

    public init(saveOutcome: SaveOutcome = .cancelled, batchOutcomes: [SaveOutcome] = []) {
        self.saveOutcome = saveOutcome
        self.batchOutcomes = batchOutcomes
    }

    public func save(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome {
        saved.append(Saved(request: request, idempotencyKey: idempotencyKey))
        return saveOutcome
    }

    public func createUpload(fileName: String, size: Int) async -> UploadSlotOutcome {
        uploads.append((fileName, size))
        return uploadOutcome
    }

    public func save(
        _ items: [SaveBatchItem],
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        batches.append(items)
        var tally = SaveTally()
        for index in items.indices {
            let outcome = await result(of: items[index], planned: index < batchOutcomes.count ? batchOutcomes[index] : saveOutcome)
            if case .sessionExpired = outcome { return .sessionExpired }
            guard each(index, outcome) else { return .cancelled }
            let fileName: String? = if case .file(let name, _, _) = items[index] { name } else { nil }
            tally.add(outcome, fileName: fileName)
        }
        return .finished(tally)
    }

    private func result(of item: SaveBatchItem, planned: SaveOutcome) async -> SaveOutcome {
        guard case .file(let name, _, let upload) = item else { return planned }
        return switch await upload("https://storage/\(name)") {
        case .uploaded: planned
        case .failed(let reason): .failed(reason)
        case .cancelled: .cancelled
        }
    }
}
