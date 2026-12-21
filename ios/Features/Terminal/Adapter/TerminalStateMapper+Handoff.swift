import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// 넘기기: 복사됨, 복사 안 됨, 5건 초과 확인.
extension TerminalStateMapper {
    /// 상한은 core가 상태에 실어 보낸 `state.limits`를 쓴다(U11-A-07).
    static func mapHandoffLine(_ line: TerminalViewState.Line, limits: TerminalLimits) -> [TerminalOutputBlockLine] {
        let handoffFirstLimit = limits.handoffFirstPage
        switch line {
        case .handedOff(let result):
            return [.handedOff(TerminalHandoffPresentation(
                items: result.items.map { TerminalItemRef(number: $0.number, title: $0.title) },
                charCountText: TerminalTextFormat.charCount(result.charCount),
                missingSummaryCount: result.missingSummaryCount,
                text: result.text,
                removedCount: result.removedCount
            ))]
        case .handoffFailed(let reason, let preview):
            return [.handoffFailed(
                reasonLabel: TerminalTextFormat.commandFailureLabel(reason),
                preview: preview,
                isClipboardDenied: reason == .clipboardDenied
            )]
        case .handoffConfirm(let total):
            var choices: [TerminalChoiceItem] = []
            if total > handoffFirstLimit {
                choices.append(TerminalChoiceItem(command: "앞\(handoffFirstLimit)", label: "앞 \(handoffFirstLimit)건만"))
            }
            choices.append(TerminalChoiceItem(command: "전부", label: "\(total)건 전부"))
            // 낱말 `취소`를 보내면 core가 취소 뒤 그 낱말을 명령으로 실행한다. 빈 입력이면 `· 취소됨`만 남는다(COM-007 규칙 5·6).
            choices.append(TerminalChoiceItem(command: "취소", label: "그 외 입력", input: ""))
            return [.handoffConfirm(total: total, instantLimit: limits.handoffInstant, choices: choices)]
        default:
            return []
        }
    }
}
