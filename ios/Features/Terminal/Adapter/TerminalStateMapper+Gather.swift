import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import SearchDomain

// 찾아두기 줄(ARC-012). 문구는 웹 `lines/search.tsx`·`output-line.tsx`와 같다.
// 찾아둔 뒤의 결과 목록은 core가 `searchResult` 줄로 이어 보내므로 `+Period`가 그린다.
extension TerminalStateMapper {
    static func mapGatherLine(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        switch line {
        case .searchSaved(let query, let total, let already):
            guard !already else {
                return [.status(tone: .warn, boldPrefix: nil, body: "이미 찾아둠: \(query)")]
            }
            return [
                .status(tone: .ok, boldPrefix: nil, body: "찾아둠: \(query)  \(total)건"),
                .status(tone: .info, boldPrefix: nil, body: total == 0 ? "맞는 자료가 저장되면 모임" : "보관함 저장한 찾기에 있음"),
            ]
        case .savedSearchList(let searches):
            return savedSearchList(searches)
        case .savedSearchPeriod(let period, let suggestion):
            return [
                .status(tone: .error, boldPrefix: nil, body: "시점은 찾아두지 않음: \(period)"),
                .chipLine(prefix: "→ ", chips: [TerminalChip(label: suggestion, command: suggestion)], suffix: "", tone: nil),
            ]
        case .savedSearchTooLong:
            // 40은 검색어 상한(ARC-012). core `TerminalLimits`에 이 값이 없어 웹과 같이 문구에 둔다.
            return [.status(tone: .error, boldPrefix: nil, body: "검색어 40자 초과")]
        case .savedSearchDeleteConfirm(let query):
            // 답은 확인 시트의 낱말 버튼으로 받는다(MOB-002 규칙 4).
            return [.status(tone: .warn, boldPrefix: "지우기?", body: savedSearchDeleteBody(query))]
        case .savedSearchDeleted(let query):
            return [.status(tone: .ok, boldPrefix: nil, body: "지움  찾아둔 \(query)")]
        case .savedSearchNotFound(let query):
            return [.status(tone: .error, boldPrefix: nil, body: "찾아둔 것 없음: \(query)")]
        default:
            return []
        }
    }

    /// 찾아둔 검색 지우기 확인 시트 문구(COM-007).
    static func gatherConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        guard case .savedSearchDeleteConfirm(let query) = line else { return nil }
        return TerminalConfirmPrompt(question: "지우기?\(savedSearchDeleteBody(query))", answer: "지우기")
    }

    /// ARC-012 규칙 6 찾아둔 목록. 순서는 서버가 최신부터 준다. 검색어를 누르면 `찾아두기 <검색어>`를 실행한다.
    private static func savedSearchList(_ searches: [SavedSearchEntry]) -> [TerminalOutputBlockLine] {
        guard !searches.isEmpty else {
            return [
                .status(tone: .info, boldPrefix: nil, body: "찾아둔 것 없음"),
                .chipLine(prefix: "→ ", chips: [TerminalChip(label: "찾아두기 <검색어>", command: "찾아두기 ")], suffix: "", tone: nil),
            ]
        }
        return [.plain(text: "\(searches.count)개 찾아둠", dim: false)] + searches.map { search in
            .chipLine(
                prefix: "",
                chips: [TerminalChip(label: search.query, command: "찾아두기 \(search.query)")],
                suffix: "  \(search.count)건",
                tone: nil
            )
        }
    }

    private static func savedSearchDeleteBody(_ query: String) -> String {
        " 찾아둔 \(query) (자료는 남음)"
    }
}
