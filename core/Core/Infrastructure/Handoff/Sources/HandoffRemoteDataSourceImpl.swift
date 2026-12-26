import CommonData
import HandoffData
import NetworkInfrastructure

@MainActor
public struct HandoffRemoteDataSourceImpl: HandoffRemoteDataSource {
    private let api: RemoteAPI
    private let eventAPI: RemoteAPI

    /// [eventAPI]는 측정 이벤트용이다. 도달 신호를 알리지 않는 전송으로 만든 것을 넘긴다.
    public init(api: RemoteAPI, eventAPI: RemoteAPI) {
        self.api = api
        self.eventAPI = eventAPI
    }

    public func compose(_ request: HandoffRequestDTO) async throws(RemoteDataSourceError) -> HandoffDTO {
        try await api.send(.post, "/handoff", body: request).decoded()
    }

    public func reportCopied(_ event: HandoffCopiedDTO) async throws(RemoteDataSourceError) {
        _ = try await eventAPI.send(.post, "/events", body: event)
    }
}
