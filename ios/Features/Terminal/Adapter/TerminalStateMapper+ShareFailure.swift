import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain

// 공유로 끝내 저장하지 못한 알림(MOB-003 규칙 6). 이유 문구는 저장 실패 줄과 같다.
extension TerminalStateMapper {
    static func mapShareFailures(_ notices: [ShareFailureNotice], limits: TerminalLimits) -> [TerminalOutputBlockLine] {
        [.status(tone: .error, boldPrefix: nil, body: "공유로 저장 못 함 \(notices.count)건")]
            + notices.map { .plain(text: "\($0.name) · \(failureText($0.reason, limits: limits))", dim: true) }
    }
}
