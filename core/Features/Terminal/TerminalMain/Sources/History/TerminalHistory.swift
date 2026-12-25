#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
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

    private struct Payload: Codable {
        let version: Int
        let input: String
        let selection: ViewJSON
        /// 줄들의 JSON. 줄이 그대로면 다시 만들지 않도록 글로 둔다.
        let lines: String
    }

    private struct VersionOnly: Decodable {
        let version: Int
    }

    static func encode(_ snapshot: Snapshot) -> String {
        payload(linesJSON: encodeLines(snapshot.lines), input: snapshot.input, selection: snapshot.selection)
    }

    /// 최근 `maxLines`줄을 JSON으로 만든다.
    static func encodeLines(_ lines: [TerminalViewState.Line]) -> String {
        kept(lines).viewJSON.text
    }

    static func payload(linesJSON: String, input: String, selection: [ItemRef]) -> String {
        let payload = Payload(version: version, input: input, selection: selection.viewJSON, lines: linesJSON)
        // 고정 모양의 값이라 인코딩은 실패하지 않는다.
        let data = (try? JSONEncoder().encode(payload)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// 모양이 다르거나 모르는 버전이면 nil. 읽지 못하는 줄은 버린다.
    static func decode(_ payload: String) -> Snapshot? {
        let data = Data(payload.utf8)
        switch (try? JSONDecoder().decode(VersionOnly.self, from: data))?.version {
        case version:
            guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
                  let selection = [ItemRef](viewJSON: payload.selection),
                  let lines = ViewJSON(text: payload.lines)?.array else { return nil }
            return Snapshot(
                lines: lines.compactMap(TerminalViewState.Line.init(viewJSON:)), input: payload.input, selection: selection
            )
        case 1:
            return TerminalHistoryV1.decode(payload)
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
