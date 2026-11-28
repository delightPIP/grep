import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// 찾아두기 줄(ARC-012).
// #202에서 만든 빈 자리다. 줄 문구는 #207에서 채운다.
extension TerminalStateMapper {
    static func mapGatherLine(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        []
    }

    /// 찾아둔 검색 지우기 확인 시트 문구. 지금은 빈 자리(nil)다.
    static func gatherConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        nil
    }
}
