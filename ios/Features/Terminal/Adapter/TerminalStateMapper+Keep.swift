import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import ItemDomain

// 담기: 저장됨, 이미 저장됨, 휴지통에 있음, 저장 안 됨.
extension TerminalStateMapper {
    static func mapKeepLine(
        _ line: TerminalViewState.Line,
        pickedNumbers: Set<Int>,
        limits: TerminalLimits
    ) -> [TerminalOutputBlockLine] {
        switch line {
        case .saved(let item):
            let headline = item.kind == .text
                ? "저장됨 (글)  \(TerminalTextFormat.textTitle(item.title))"
                : "저장됨  \(withSource(item))"
            let headlineLine: TerminalOutputBlockLine = .status(tone: .ok, boldPrefix: nil, body: headline)
            return [headlineLine] + (savedResult(item).map { [$0] } ?? [])
        case .alreadySaved(let item):
            return [
                .status(tone: .warn, boldPrefix: nil, body: "이미 저장됨 → \(item.number)번 (새로 만들지 않음)"),
                .itemRow(mapRow(item, isPicked: pickedNumbers.contains(item.number))),
                .commandHint(prefix: "→ ", command: "고르기 \(item.number)", suffix: ""),
            ]
        case .inTrash(let number):
            return [.status(tone: .warn, boldPrefix: nil, body: "휴지통에 있음 → \(number)번. 되살리기 \(number)")]
        case .saveFailed(let reason, let recovery):
            let headline = "저장 안 됨: \(failureText(reason, limits: limits))\(recoverySuffix(reason, recovery))"
            var result: [TerminalOutputBlockLine] = [.status(tone: .error, boldPrefix: nil, body: headline)]
            if case .retry(let command) = recovery {
                result.append(.commandHint(prefix: "→ 다시: ", command: command, suffix: ""))
            }
            return result
        default:
            return []
        }
    }

    private static func withSource(_ item: ItemSummary) -> String {
        if let source = item.source, !source.isEmpty {
            return "\(item.title) (\(source))"
        }
        return item.title
    }

    /// ARC-005 규칙 10. 담기 줄 아래 `· 요약 생성 중` 자리에 처리 결과를 둔다.
    /// 끝나면 흐린 한 줄 요약, 본문을 못 가져오거나 실패하면 그 문구다. 보일 것이 없으면 nil.
    private static func savedResult(_ item: ItemSummary) -> TerminalOutputBlockLine? {
        if isProcessing(item) { return .plain(text: "· 요약 생성 중", dim: true) }
        if item.status == .failed {
            return .status(tone: .warn, boldPrefix: nil, body: "요약 못 만듦  제목·출처만 넘김")
        }
        if item.status == .blocked {
            guard let reason = item.blockedReason else { return nil }
            // 파일 이유(COM-004)에는 `제목·링크만 저장`을 붙이지 않는다.
            let tail = item.kind == .link ? "  제목·링크만 저장" : ""
            return .status(tone: .warn, boldPrefix: nil, body: "본문 못 가져옴: \(blockedReasonLabel(reason))\(tail)")
        }
        guard let summary = item.listSummary else { return nil }
        if let partial = item.partialNote, !partial.isEmpty {
            return .plain(text: "\(summary) (\(partial))", dim: true)
        }
        return .plain(text: summary, dim: true)
    }

    static func failureText(_ reason: SaveFailure, limits: TerminalLimits) -> String {
        switch reason {
        case .disconnected: "연결 끊김"
        case .timedOut: "응답 없음"
        case .serverError: "서버 오류"
        case .unsupportedFormat(let ext): "받지 않는 형식 (.\(ext))"
        case .tooLarge(let fileName, let bytes): "\(limits.uploadMaxMegabytes)MB 넘음 (\(fileName) · \(TerminalTextFormat.megabytes(bytes)))"
        case .textTooLarge(let bytes, let limitMegabytes): "\(limitMegabytes)MB 넘음 (글 · \(TerminalTextFormat.megabytes(bytes)))"
        case .unreadable: "읽지 못함"
        }
    }

    private static func recoverySuffix(_ reason: SaveFailure, _ recovery: SaveRecovery) -> String {
        switch recovery {
        case .inputKept:
            return "  입력은 남겨 둠"
        case .file(let name):
            switch reason {
            case .disconnected, .timedOut, .serverError, .unreadable:
                return " (\(name))"
            case .unsupportedFormat, .tooLarge, .textTooLarge:
                return ""
            }
        case .retry:
            return ""
        }
    }
}
