import CommonData
import CommonTesting
import HandoffData

/// `HandoffRemoteDataSource` 대역.
@MainActor
public final class FakeHandoffRemoteDataSource: HandoffRemoteDataSource {
    public let compositions = RemoteStub<HandoffRequestDTO, HandoffDTO>()
    public let events = RemoteStub<HandoffCopiedDTO, Void>()

    public init() {}

    public func compose(_ request: HandoffRequestDTO) async throws(RemoteDataSourceError) -> HandoffDTO {
        try compositions.reply(to: request)
    }

    public func reportCopied(_ event: HandoffCopiedDTO) async throws(RemoteDataSourceError) {
        try events.reply(to: event)
    }
}
