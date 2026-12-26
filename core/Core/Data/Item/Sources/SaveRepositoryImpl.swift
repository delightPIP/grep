import GrepData
import ItemDomain
import NetworkInfrastructure

/// `SaveRepository`를 서버 API로 채운다.
@MainActor
public final class SaveRepositoryImpl: SaveRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func save(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ItemsAPI.save(request, transport: httpTransport, accessToken: token, idempotencyKey: idempotencyKey)
        }
    }

    public func createUpload(fileName: String, size: Int) async -> UploadSlotOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ItemsAPI.createUpload(fileName: fileName, size: size, transport: httpTransport, accessToken: token)
        }
    }

    /// 토큰은 한 번만 받아 묶음 전체에 쓴다. 건마다 받으면 보내는 사이 바뀐 계정에 나머지를 저장할 수 있다.
    public func save(
        _ items: [SaveBatchItem],
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SaveBatch.save(items, transport: httpTransport, accessToken: token, each: each)
        }
    }
}
