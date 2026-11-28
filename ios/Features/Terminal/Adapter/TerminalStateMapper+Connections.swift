import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// AI 도구 연결 줄(ACC-002 규칙 7·10·11). 문구는 웹 `lines/connection.tsx`·`output-line.tsx`와 같다.
extension TerminalStateMapper {
    static func mapConnectionLine(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        switch line {
        case .connectionList(let mcpUrl, let connections):
            return connectionList(mcpUrl: mcpUrl, connections: connections)
        case .disconnectConfirm(_, let client):
            // 답은 확인 시트의 낱말 버튼으로 받는다(MOB-002 규칙 4).
            return [.status(tone: .warn, boldPrefix: "끊기?", body: disconnectBody(client))]
        case .disconnected(let client, let already):
            return already
                ? [.status(tone: .warn, boldPrefix: nil, body: "이미 끊김  \(client)")]
                : [.status(tone: .ok, boldPrefix: nil, body: "끊김  \(client)")]
        case .connectionNotFound(let number):
            return [.status(tone: .error, boldPrefix: nil, body: "없는 연결: \(number)")]
        case .connectionEnded(let client, let reason):
            return [
                .status(tone: .warn, boldPrefix: nil, body: "연결 끊김: \(client) (\(endReasonLabel(reason)))"),
                .chipLine(prefix: "→ ", chips: [TerminalChip(label: "연결", command: "연결")], suffix: "", tone: nil),
            ]
        default:
            return []
        }
    }

    /// 연결 끊기 확인 시트 문구(COM-007).
    static func connectionConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        guard case .disconnectConfirm(_, let client) = line else { return nil }
        return TerminalConfirmPrompt(question: "끊기?\(disconnectBody(client))", answer: "끊기")
    }

    /// ACC-002 규칙 7·10: 연결 주소 안내 두 줄, 그 아래 목록. 읽은 적 없는 연결은 `읽음` 칸을 뺀다.
    private static func connectionList(mcpUrl: String, connections: [ConnectionEntry]) -> [TerminalOutputBlockLine] {
        let guide: [TerminalOutputBlockLine] = [
            .status(tone: .info, boldPrefix: nil, body: "연결 주소  \(mcpUrl)"),
            .plain(text: "  AI 도구의 연결(MCP) 설정에 이 주소를 넣고 그렙 계정으로 로그인. 연결한 도구는 검색·읽기만 가능", dim: true),
        ]
        guard !connections.isEmpty else {
            return guide + [.status(tone: .info, boldPrefix: nil, body: "연결 0개")]
        }
        let rows: [TerminalOutputBlockLine] = connections.map { connection in
            let read = connection.lastReadAt.map { "  읽음 \(connectionDay($0))" } ?? ""
            return .plain(text: "\(connection.number)  \(connection.client)  연결 \(connectionDay(connection.connectedAt))\(read)", dim: false)
        }
        return guide
            + [.plain(text: "\(connections.count)개 연결", dim: false)]
            + rows
            + [.chipLine(prefix: "→ ", chips: [TerminalChip(label: "연결 끊기 <번호>", command: "연결 끊기 ")], suffix: "", tone: nil)]
    }

    private static func disconnectBody(_ client: String) -> String {
        " \(client) (다시 연결하려면 처음부터)"
    }

    /// ACC-002 규칙 11 연결이 끝난 이유(웹 `CONNECTION_END_REASON`).
    private static func endReasonLabel(_ reason: ConnectionEndReason) -> String {
        switch reason {
        case .expired: "로그인 만료"
        case .revoked: "다른 기기에서 끊음"
        }
    }

    /// 한국 날짜 `M/D`(웹 `connectionDay`). 읽지 못하는 값은 그대로 둔다.
    private static func connectionDay(_ iso8601: String) -> String {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = ISO8601DateFormatter().date(from: iso8601) ?? withFraction.date(from: iso8601) else { return iso8601 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)/\(parts.day ?? 0)"
    }
}
