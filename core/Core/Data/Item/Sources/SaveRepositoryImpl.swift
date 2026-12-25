import GrepData
import ItemDomain
import NetworkInfrastructure

/// `SaveRepository`를 서버 API로 채운다.
@MainActor
public final class SaveRepositoryImpl: SaveRepository {
    private let httpTransport: any HTTPTransport

    public init(httpTransport: any HTTPTransport) {
        self.httpTransport = httpTransport
    }

    public func save(_ request: SaveRequest, idempotencyKey: String, accessToken: String) async -> SaveOutcome {
        await ItemsAPI.save(request, transport: httpTransport, accessToken: accessToken, idempotencyKey: idempotencyKey)
    }

    public func createUpload(fileName: String, size: Int, accessToken: String) async -> UploadSlotOutcome {
        await ItemsAPI.createUpload(fileName: fileName, size: size, transport: httpTransport, accessToken: accessToken)
    }

    public func save(
        _ items: [SaveBatchItem],
        accessToken: String,
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        await SaveBatch.save(items, transport: httpTransport, accessToken: accessToken, each: each)
    }
}
