import ConnectionDomain
import NetworkInfrastructure

/// 그렙을 열 때 부르는 연결 API(api/openapi.yaml `takeConnectionNotices`).
/// 실패해도 화면 흐름을 막지 않으므로 결과는 성공 여부만 본다.
public enum ConnectionNoticesAPI {
    private static let noticesPath = "/connections/notices"
    private static let successStatuses = 200..<300

    /// 이미 읽은 알림의 연결 번호. 서버는 여기 적힌 것만 본 것으로 표시한다(ADR-0030).
    private struct SeenBody: Encodable {
        let seen: [Int]
    }

    private struct NoticesBody: Decodable {
        let ended: [EndedConnection]
    }

    private struct EndedConnection: Decodable {
        /// 번호를 주지 않는 옛 서버는 돌려주면서 본 것으로 표시하므로 확인을 보낼 것이 없다.
        let number: Int?
        let client: String
        let reason: ConnectionEndReason
    }

    /// 알릴 끊긴 연결. 받거나 읽지 못하면 빈 배열이고, 읽었다고 알리지 않았으므로 다음에 열 때 서버가 다시 준다.
    @MainActor
    public static func take(transport: any HTTPTransport, accessToken: String) async -> [ConnectionNotice] {
        // 응답이 온 뒤 취소됐으면 화면에 보이지 못한다. 읽었다고 알리지 않는다.
        guard let ended = await post(seen: [], transport: transport, accessToken: accessToken), !Task.isCancelled else { return [] }
        let numbers = ended.compactMap(\.number)
        if !numbers.isEmpty {
            // 답을 기다리지 않는다. 기다리는 동안 취소되면 알림을 잃고, 확인이 실패하면 다음에 열 때 한 번 더 알릴 뿐이다.
            Task { @MainActor in _ = await post(seen: numbers, transport: transport, accessToken: accessToken) }
        }
        return ended.map { ConnectionNotice(client: $0.client, reason: $0.reason) }
    }

    @MainActor
    private static func post(seen: [Int], transport: any HTTPTransport, accessToken: String) async -> [EndedConnection]? {
        let result = await ItemsAPI.post(
            noticesPath, body: SeenBody(seen: seen), headers: [:], transport: transport, accessToken: accessToken
        )
        guard case .success(let response) = result, successStatuses.contains(response.status) else { return nil }
        return ItemsAPI.decode(NoticesBody.self, from: response.body)?.ended
    }
}
