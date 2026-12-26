import FeatureTerminalInterface
import ItemDomain
import PresentationCommon

/// 이 기기에 남기는 터미널 기록의 모양(COM-009). `TerminalHistoryRecord.payload`에 JSON으로 넣는다.
/// 줄과 선택은 코어 화면 계약 JSON(`ViewJSON`, ADR-0018)으로 남긴다. 버전 1 기록은 `TerminalHistoryV1`이 읽는다.
/// 플랫폼은 해석하지 않는다. 읽지 못하는 기록은 없는 것으로 본다.
enum TerminalHistory {
    /// 남기는 출력 줄 수(COM-009 값). 넘으면 오래된 줄부터 버린다.
    static let maxLines = 200
    private static let version = 2

    /// 남기는 값: 출력, 치던 글, 선택(COM-009 규칙 1).
    struct Snapshot: Equatable {
        var lines: [TerminalViewState.Line]
        var input: String
        var selection: [ItemRef]
    }

    static func encode(_ snapshot: Snapshot) -> String {
        payload(linesJSON: encodeLines(snapshot.lines), input: snapshot.input, selection: snapshot.selection)
    }

    /// 최근 `maxLines`줄을 JSON으로 만든다.
    static func encodeLines(_ lines: [TerminalViewState.Line]) -> String {
        kept(lines).viewJSON.text
    }

    /// [linesJSON]은 줄들의 JSON이다. 줄이 그대로면 다시 만들지 않도록 글로 받아 글로 넣는다.
    static func payload(linesJSON: String, input: String, selection: [ItemRef]) -> String {
        ViewJSON.object([
            "version": .int(version), "input": .string(input), "selection": selection.viewJSON, "lines": .string(linesJSON),
        ]).text
    }

    /// 모양이 다르거나 모르는 버전이면 nil. 읽지 못하는 줄은 버린다.
    static func decode(_ payload: String) -> Snapshot? {
        guard let payload = ViewJSON(text: payload), let input = payload["input"]?.string,
              let selection = [ItemRef](viewJSON: payload["selection"]),
              let lines = payload["lines"]?.string.flatMap(ViewJSON.init(text:))?.array else { return nil }
        switch payload["version"]?.int {
        case version:
            return Snapshot(
                lines: lines.compactMap(TerminalViewState.Line.init(viewJSON:)), input: input, selection: selection
            )
        case 1:
            return Snapshot(lines: lines.compactMap(TerminalHistoryV1.line), input: input, selection: selection)
        default:
            return nil
        }
    }

    /// 넘친 만큼 앞을 버린다. 덩어리 중간에서 시작하지 않도록 명령 줄부터 남긴다.
    private static func kept(_ lines: [TerminalViewState.Line]) -> [TerminalViewState.Line] {
        guard lines.count > maxLines else { return lines }
        let recent = lines.suffix(maxLines)
        let fromPrompt = recent.drop { !$0.isPrompt }
        return Array(fromPrompt.isEmpty ? recent : fromPrompt)
    }
}

extension TerminalViewState.Line {
    fileprivate var isPrompt: Bool {
        if case .prompt = self { true } else { false }
    }
}
