import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// 가져오기 줄(commands 6절 가져오기, COM-004). 진행·결과 문구는 웹 `lines/import.tsx`·`output-line.tsx`와 같고,
// `가져오기`를 친 안내만 앱 문구(MOB-002 규칙 8)다.
// 한 번 상한은 core `TerminalLimits.importMax`에서 받는다(#195).
extension TerminalStateMapper {
    static func mapImportLine(_ line: TerminalViewState.Line, limits: TerminalLimits) -> [TerminalOutputBlockLine] {
        let importMax = limits.importMax
        switch line {
        case .importPrompt:
            // MOB-002 규칙 8: 앱에는 북마크 파일을 받을 길이 없어 안내 한 줄만 보이고 가져오기 칩은 두지 않는다.
            return [.status(tone: .info, boldPrefix: nil, body: "가져오기는 웹·데스크톱에서 (북마크 파일을 끌어다 놓기)")]
        case .importProgress(let done, let total):
            return [
                .status(tone: .info, boldPrefix: nil, body: "가져오는 중  \(done) / \(total)건"),
                .plain(text: "  다른 명령을 쳐도 계속됨", dim: true),
            ]
        case .importFinished(let saved, let skipped, let failed, let overLimit, let failedUrls):
            // 실패 링크는 줄마다(시안 Import ③). 상한을 넘은 건수는 나눠서 다시 치게 한다(#127).
            var result: [TerminalOutputBlockLine] = [
                .status(tone: .ok, boldPrefix: nil, body: "저장 \(saved)건 · 건너뜀 \(skipped)건 (이미 저장됨) · 실패 \(failed)건"),
            ]
            result += failedUrls.map { .plain(text: "  실패: \($0)", dim: true) }
            if overLimit > 0 {
                result.append(.chipLine(
                    prefix: "\(importMax)건 넘어 안 가져옴 \(overLimit)건  → 나눠서 다시: ",
                    chips: [TerminalChip(label: "가져오기", command: "가져오기")],
                    suffix: "",
                    tone: .warn
                ))
            }
            return result
        case .importTooLarge(let bytes, let limitMegabytes):
            // COM-005 값: 북마크 파일 크기 상한을 넘어 시작하지 않았다. 나눠서 다시 치게 한다.
            return [.chipLine(
                prefix: "가져오기 안 됨: \(limitMegabytes)MB 넘음 (\(TerminalTextFormat.megabytes(bytes)))  → 나눠서 다시: ",
                chips: [TerminalChip(label: "가져오기", command: "가져오기")],
                suffix: "",
                tone: .error
            )]
        case .importSuggest:
            // 제안만 한다. 실수로 수백 건이 들어가지 않게 가져오기는 사용자가 친다(#172).
            return [.chipLine(prefix: "→ 북마크 파일이면: ", chips: [TerminalChip(label: "가져오기", command: "가져오기")], suffix: "", tone: nil)]
        default:
            return []
        }
    }
}
